"""Run after supplying the same two source roots as interop.py. See README."""
from interop import replay,root,ref,dest,signals,inputwav,encode_reference
import tempfile,sys,os,csv,subprocess
from pathlib import Path
cc=os.getenv('CC','clang')
lc=root/'Vendor/liblc3'
mic=root/'Sources/MicAudio'
sw=root/'Sources/RemoteCore'
def cmd(*args):
    subprocess.run([str(x)for x in args],check=True)
with tempfile.TemporaryDirectory() as work:
    os.chdir(work)
    cmd(cc,'-O2','-std=c11','-I',lc/'include','-I',lc/'src','-I',mic/'include','-c',
        *sorted((lc/'src').glob('*.c')),mic/'MicAudio.c')
    extra=['-framework','CoreAudio','-framework','CoreFoundation'] if sys.platform=='darwin' else []
    cmd('swiftc','-O','-swift-version','6','-I',lc/'include','-I',mic/'include',
        sw/'Audio.swift',sw/'Radio.swift',root/'Tests/RadioFixtures/RadioFixtures.swift',
        replay/'Wire.swift',*sorted(Path('.').glob('*.o')),*extra,'-o','wire')
    tracks=[]
    for name,signal in signals.items():
        inputwav(signal)
        for mode in ('normal','HR'):
            for enc,fold in [('ETSI-float','floating_point'),('ETSI-fixed','fixed_point')]:
                p=Path(','.join((name,mode,enc)))
                p.write_bytes(encode_reference(ref/fold/'LC3plus',mode=='HR'))
                tracks.append(str(p))
    with open('rows.csv','w') as w:
        subprocess.run(['./wire',*tracks],stdout=w,check=True)
    rows=list(csv.DictReader(open('rows.csv')))
    assert len(rows)==1152
    (dest/'wire.csv').write_bytes(Path('rows.csv').read_bytes())
    for mode in ('normal','HR'):
        group=[r for r in rows if r['mode']==mode]
        print(mode,len(group),{key:sum(int(r[key])for r in group)for key in ('callbacks','frames','concealed','reports','down','emissions','queued_tail','pcm_compared')})

