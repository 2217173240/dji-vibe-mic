"""A deterministic signal family for DSP verification. It contains no speech data."""
import argparse, csv, math
from pathlib import Path
import numpy as np
from scipy.signal import butter, sosfilt, lfilter, windows

fs = 48000
block = 240
clips = 96000
voicing = [110, 185, 265]
peaks = [.01, .08, .2, .3, .375, .4, .5, .6, .75, .9, .98]
cases = [(int(p), n, a) for p in voicing for n in [0, .01, .1] for a in peaks]
rng = np.random.Generator(np.random.PCG64(1286120))

def normalized(x):
    return x/np.max(np.abs(x))

def template(p):
    # Each 2 s sample contains quiet gaps, quasi-periodic pulses through
    # resonators, aperiodic frication, a low-frequency transient, a short click.
    x = np.zeros(clips)
    seq = [(720,1120,2450),(310,2170,2900),(400,810,2220),(480,1770,2520),(630,1000,2500)]
    for j, freqs in enumerate(seq):
        start = (110 + 342*j)*48
        t = np.arange(251*48)/fs
        ph = np.cumsum(p*(1+.06*np.sin(2*np.pi*3*t)+.008*np.sin(2*np.pi*23*t)-.025*j))/fs
        impulses = np.diff(ph%1, prepend=0) < -.5
        exc = lfilter([1.],[1.,-.93],impulses.astype(float))
        exc = np.diff(exc,prepend=0)
        for freq, width in zip(freqs, [75,100,145]):
            r = np.exp(-np.pi*width/fs)
            theta = 2*np.pi*freq*(1+.0006*(p-110))/fs
            exc = lfilter([1.],[1.,-2*r*np.cos(theta),r*r],exc)
        x[start:start+len(t)] += [0.38,.85,.68,.29,.63][j]*normalized(exc)*windows.tukey(len(t),.43)
        if j in (1,2,4):
            z = sosfilt(butter(4,[3400,10300],fs=fs,btype="bandpass",output="sos"),rng.normal(size=68*48))
            x[start-len(z):start] = .25*normalized(z)*windows.tukey(len(z),.8)
        if j==2:
            t = np.arange(57*48)/fs
            x[start:start+len(t)] += .9*normalized(np.sin(2*np.pi*95*t)*np.exp(-t*68))
        if j==3:
            x[start+2*48:start+2*48+3] += [1,-.45,.26]
    noise = sosfilt(butter(3,[80,13000],fs=fs,btype="bandpass",output="sos"),rng.normal(size=clips))
    return normalized(x),noise/(np.mean(noise**2)**.5)

def build(path):
    signals={p:template(p) for p in voicing}
    with path.open("wb") as f:
        for p,n,a in cases:
            x,noise=signals[p]
            inp = normalized(x+n*noise*np.sqrt(np.mean(x**2)))*a
            f.write(np.ascontiguousarray(inp,dtype="<f4").tobytes())

def frame_gain(x):
    # Experimental bound on block gain. Only information inside this
    # 5 ms frame and earlier is available. No future frame is accessed.
    z=x.reshape(-1,block)
    targets = np.minimum(2,.95/np.maximum(1e-12,np.max(np.abs(z),axis=1)))
    gains = np.zeros(len(z))
    current=2.
    for i,limit in enumerate(targets):
        current = min(limit,2-(2-current)*np.exp(-.005/.08))
        gains[i]=current
    y=(z*gains[:,None]).ravel()
    assert np.max(np.abs(y)) <= .9500001
    return y,np.max(np.abs(np.diff(gains)))

def rms(x):
    return math.sqrt(np.mean(np.square(x)))

def db(x):
    return 20*math.log10(max(x,1e-8))

def calc(x,y):
    coeff=np.mean(x*y)/np.mean(x*x)
    rel=rms(y-coeff*x)/rms(y)
    residual=y-2*x
    step=np.abs(np.diff(residual))
    return (float(np.max(np.abs(y))),db(rms(y)),db(coeff),db(rel),
            db(rms(residual)/(2*rms(x))),np.max(step[block-1::block]),db(rms(step[block-1::block])))

def summarize(path,out):
    with path.open("rb") as f, out.open("w",newline="") as dst:
        w=csv.writer(dst,lineterminator="\n")
        fields = ("peak","rms_dbfs","ls_gain_db","residual_db","error_f2_db","boundary_peak","boundary_rms_db")
        w.writerow(["f0_hz","noise_rms_rel","peak_in","raw_peak","raw_rms_dbfs","over_knee_pct","over_knee_frame_pct",
                    "frame_gain_max_change"]+[x+"_"+s for x in ("stock","block","unity") for s in fields])
        for p,n,a in cases:
            x,y=np.fromfile(f,dtype="<f4",count=2*clips).astype(np.float64).reshape(2,-1)
            ax=np.abs(x)
            high=ax>.375
            expected=2*x
            expected[high]=np.sign(x[high])*(1-1/(32*ax[high]-8))
            assert ax.size==clips and np.isfinite(y).all() and np.max(np.abs(expected-y))<1e-6
            alt,dg=frame_gain(x)
            values=[p,n,a,np.max(ax),db(rms(x)),100*np.mean(high),100*high.reshape(-1,block).any(axis=1).mean(),dg,
                    *calc(x,y),*calc(x,alt),*calc(x,x)]
            w.writerow([f"{v:.9g}" for v in values])
        assert not f.read(1)
    print(f"{len(cases)} synthetic probes / {len(cases)*clips} samples / {out.name}")

if __name__=="__main__":
    parser=argparse.ArgumentParser()
    parser.add_argument("path",type=Path)
    parser.add_argument("out",nargs="?",type=Path)
    args=parser.parse_args()
    if args.out: summarize(args.path,args.out)
    else: build(args.path)

