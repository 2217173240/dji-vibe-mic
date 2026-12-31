"""ETSI TS 103 634 1.7.1 cross-codec check, synthetic only. No external code bundled."""
import csv,os,struct,subprocess,sys,tempfile,wave
from pathlib import Path
import numpy as np
from scipy.signal import chirp,windows
from speech import template,normalized

replay=Path(__file__).resolve().parent
root=Path(sys.argv[1]).resolve()
ref=Path(sys.argv[2]).resolve()
dest=Path(sys.argv[3]).resolve() if len(sys.argv)>3 else replay.parent/'data'
dest.mkdir(parents=True,exist_ok=True)
fs=48000;N=2*fs;length=240;bpf=111;rate=177600;nf=N//length
t=np.arange(N)/fs
nois=np.random.Generator(np.random.PCG64(2468)).normal(0,.07,N)
tones={f"sine-{hz}":.125*np.sin(2*np.pi*hz*t)for hz in [50,1000,8000,19000,22000]}
x,background=template(128)
signals=dict(**tones)
signals.update(silence=t*0, noise=nois, sweep=.16*chirp(t,30,2,23000,method='logarithmic'),
              voice=.43*x, noisy=.7*normalized(x+.003*background),
              transient=np.where(np.arange(N)%3973==0,.74,0),
              steps=np.repeat([.001,.01,.1,.2,.35,.5,.75,.95],N//8)*np.sin(2*np.pi*811*t))
def output(command,raw=None):
 r=subprocess.run([str(s)for s in command],input=raw,capture_output=True)
 if r.returncode!=0:raise RuntimeError((command,r.returncode,r.stderr[-500:],r.stdout[-240:]))
 return r.stdout
def inputwav(a):
 data=np.rint(a*32768)
 assert np.max(np.abs(data))<32767
 with wave.open('input.wav','wb')as w:
  w.setparams((1,2,fs,0,'NONE',''))
  w.writeframes(data.astype('<i2').tobytes())
 return data/32768.
def wave24(fn):
 with wave.open(fn,'rb')as w:
  assert w.getnchannels()==1 and w.getsampwidth()==3 and w.getframerate()==fs
  b=w.readframes(w.getnframes())
 p=np.frombuffer(b,dtype=np.uint8).reshape(-1,3).astype(np.int32)
 q=(p[:,0]+256*p[:,1]+65536*p[:,2])
 q[q>=8388608]-=16777216
 return q.astype(np.float64)/8388608
def decode_reference(exe,bits,hr):
 # ETSI's binary wrapper is separate from the DJI radio envelope.
 hdr=struct.pack('<10H',0xcc1c,20,480,1776,1,500,0,N&65535,N>>16,int(hr))
 wrapped=hdr+b''.join(struct.pack('<H',bpf)+bits[j:j+bpf]for j in range(0,len(bits),bpf))
 Path('packets.bin').write_bytes(wrapped)
 output([exe,'-q','-D','-dc','0','-bps','24','packets.bin','decoded.wav'])
 pcm=wave24('decoded.wav')
 assert len(pcm)==N,(len(pcm),exe)
 return pcm
def encode_reference(exe,hr):
 cmd=[exe,'-q','-E','-dc','0','-frame_ms','5']+(['-hrmode']if hr else [])
 output(cmd+['input.wav','encoded.bin',rate])
 data=Path('encoded.bin').read_bytes()
 m,hs,sr,br,ch,dur,ep,lo,hi,flag=struct.unpack_from('<10H',data)
 assert (m,sr,br,ch,dur,ep,lo+(hi<<16),flag)==(0xcc1c,480,1776,1,500,0,N,hr)
 assert hs in (20,22) and len(data)==hs+nf*(2+bpf)
 assert all(struct.unpack_from('<H',data,j)[0]==bpf for j in range(hs,len(data),2+bpf))
 return b''.join(data[j+2:j+2+bpf]for j in range(hs,len(data),2+bpf))
def local_decode(bits,hr):
 raw=output(['./interop','dec-hr' if hr else 'product'],bits)
 frames=np.frombuffer(raw,dtype=np.dtype([('status','<i4'),('samples','<f4',(length,))]))
 pcm=frames['samples'].ravel().astype(float)
 assert len(pcm)==N and np.isfinite(pcm).all()
 return pcm,int(np.count_nonzero(frames['status']))
def rm(x):
 return np.mean(x**2)**.5
def compare(x,y):
 a,b=rm(x),rm(y)
 corr=np.mean(x*y)/(a*b) if min(a,b)>1e-7 else None
 rel=20*np.log10(max(rm(y-x)/a,1e-10)) if a>1e-7 else None
 return corr,rel
def f(x):
 return "" if x is None else f"{x:.10g}"
def run():
 rows=[]
 lc=root/'Vendor/liblc3'
 mic=root/'Sources/MicAudio'
 cc=[os.getenv('CC','clang'),'-std=c11','-O2','-I',lc/'include','-I',lc/'src','-I',mic/'include',
      mic/'MicAudio.c',replay/'interop.c',*sorted((lc/'src').glob('*.c')),'-lm','-o','interop']
 if sys.platform=='darwin':cc+=['-framework','CoreAudio','-framework','CoreFoundation']
 output(cc)
 fl=ref/'floating_point/LC3plus'; fx=ref/'fixed_point/LC3plus'
 for name,s in signals.items():
  original=inputwav(s)
  for hr in [0,1]:
   for enc,exe in [('ETSI-float',fl),('ETSI-fixed',fx),('liblc3',None)]:
    bits=(encode_reference(exe,hr) if exe else
       output(['./interop','enc-hr' if hr else 'enc-normal'],original.astype('<f4').tobytes()))
    assert len(bits)==nf*bpf
    truth=decode_reference(fl,bits,hr)
    fixed=decode_reference(fx,bits,hr)
    vm,failed=local_decode(bits,False)
    ctl,chrfail=local_decode(bits,True)
    for decoder,y,ret,match in [('ETSI-float',truth,None,1),('ETSI-fixed',fixed,None,1),
               ('VMDecode',vm,failed,1-hr),('liblc3-hr',ctl,chrfail,hr)]:
     corr,rel=compare(truth,y)
     sig,err=compare(original[:-120],y[120:])
     rows.append(dict(signal=name,mode='HR' if hr else 'normal',encoder=enc,decoder=decoder,
         matched_mode=match,frames=nf,status_nonzero='' if ret is None else ret,peak=f(np.max(np.abs(y))),
         output_rms=f(rm(y)),corr_ref=f(corr),error_ref_db=f(rel),corr_input_120=f(sig),error_input_120_db=f(err)))
  print(name,len(rows),flush=True)
 with (dest/'interop.csv').open('w',newline='')as fobj:
  w=csv.DictWriter(fobj,fieldnames=list(rows[0]),lineterminator='\n')
  w.writeheader();w.writerows(rows)
assert sys.byteorder=='little'
if __name__=='__main__':
 with tempfile.TemporaryDirectory() as work:
  os.chdir(work)
  run()

