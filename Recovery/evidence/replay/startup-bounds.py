"""Counterfactual delay sweep and continuous-render bounds. Only changes temporary copies.
The lower bound assumes monotonically published contiguous source samples, no jumps,
no PLC/resynthesis and adjacent-point interpolation as in the original driver.
"""
from pathlib import Path
from collections import defaultdict
from concurrent.futures import ThreadPoolExecutor
import shlex
import csv,subprocess,tempfile,io,os,sys
here=Path(__file__).resolve().parent
repo=Path(sys.argv[1]).resolve()
dest=Path(sys.argv[2]).resolve()
dest.mkdir(parents=True,exist_ok=True)
header=(repo/'Driver/Buffer.h').read_text()
text=(here/'startup-grid.c').read_text()
def substitute(s,needle,repl):
    assert s.count(needle)==1,needle
    return s.replace(needle,repl)
text=substitute(text,'out[1024]','out[2048]')
text=substitute(text,'int start=-1,','int need[3]={0};\n    int start=-1,')
text=substitute(text,'unsigned before=q.tail;',r'''
        /* H=q.head; the k-th output uses floor((k-1)*rate), plus its neighbour.
           H >= 2 therefore permits ceil((H-1)/rate) contiguous outputs.
           Any start S must obey S >= t+n-ceil((H-1)/rate) at every render. */
        const int step[3]={998,1000,1002};
        for (int k=0; k<3;k++){
            int allowed=q.head>1 ? (int)(((q.head-1)*1000+step[k]-1)/step[k]) : 0;
            int cutoff=(int)t+(int)block-allowed;
            if(cutoff>need[k])need[k]=cutoff;
        }
        unsigned before=q.tail;''')
text=substitute(text,'phase,first,zeros,runs,skip_est','phase,first,zeros,runs,skip_est,slow,center,fast')
text=substitute(text,r'%d,%d,%d,%d\n",family,seed,block,maxDelay,phase,start,zeros,edges,excess);',
              r'%d,%d,%d,%d,%d,%d,%d\n",family,seed,block,maxDelay,phase,start,zeros,edges,excess,need[0],need[1],need[2]);')
text=substitute(text,'const unsigned render[]={128,256,480,512,1024};',r'''
    const unsigned render[]={128,256,480,512,1024,64,192,384,960,2048};''')
text=substitute(text,'for(unsigned b=0;b<5;b++)','for(unsigned b=0;b<10;b++)')
text=substitute(text,'simulate(f,seed,render[b],delay[d],seed%4*(render[b]/4));',
    'simulate(f,b<5?seed:seed+131071,render[b],delay[d],b<5?seed%4*(render[b]/4):(seed*73+37)%render[b]);')
lead='uint64_t lead = available > burst ? available - burst : 0;'
def trial(delta):
    h=header
    if delta:
        h=substitute(h,lead,lead+'''
        if (burst && burst < Prime && available % burst != 0) {
            uint64_t assumed = burst + '''+str(delta)+''';
            if (assumed > Prime) assumed = Prime;
            lead = available - assumed;
        }''')
    with tempfile.TemporaryDirectory() as tmp:
        tmp=Path(tmp)
        (tmp/'Buffer.h').write_text(h)
        (tmp/'sim.c').write_text(text)
        subprocess.run([os.getenv('CC','clang'),'-std=c11',*shlex.split(os.getenv('GRID_CFLAGS','-O3')),'-I',tmp,
            '-I',repo/'Sources/MicAudio/include',tmp/'sim.c','-lm','-o',tmp/'sim'],check=True)
        raw=subprocess.check_output([tmp/'sim'],text=True)
    ans=[tuple(map(int,r)) for r in csv.reader(io.StringIO(raw)) if r[0]!='family']
    assert len(ans)==24000
    return ans
def summary(data,stock,inc):
    groups=defaultdict(list)
    for x,y in zip(stock,data):
        assert x[:5]==y[:5] and x[-3:]==y[-3:]
        family,seed,n,jitter,phase,first,zeros,runs,skip,slow,center,fast=y
        assert slow<=center<=fast
        if first<slow: assert zeros>0 or skip>0,(x,y)
        if first>=fast and skip==0: assert zeros==0,(x,y)
        groups['original' if seed<100 else 'holdout',family].append((x,y))
    for (grid,kind),pairs in sorted(groups.items()):
        tr=len(pairs)
        shifts=[y[5]-x[5] for x,y in pairs]
        delta=lambda i,j:sum(y[i]<y[j] for x,y in pairs)
        count=lambda cond:sum(bool(cond(x,y))for x,y in pairs)
        out=dict(grid=grid,family=kind,added_burst_cap_ms=inc/48,trials=tr,
            undersupply_even_at_998=delta(5,9),undersupply_at_one=delta(5,10),enough_even_at_1002=tr-delta(5,11),
            gaps=count(lambda x,y:y[6]),new_gaps=count(lambda x,y:not x[6] and y[6]),
            cleared_gaps=count(lambda x,y:x[6] and not y[6]),gap_samples=sum(y[6]for x,y in pairs),
            skip_est_runs=count(lambda x,y:y[8]),later=count(lambda x,y:y[5]>x[5]),
            earlier=count(lambda x,y:y[5]<x[5]),
            mean_shift_ms=round(sum(shifts)/tr/48,6),max_shift_ms=round(max(shifts)/48,6),
            worst_minimum_extra_ms=round(max(max(0,y[9]-y[5])for x,y in pairs)/48,6))
        yield out
def show(rows,delta):
    for g in ('original','holdout'):
        v=[r for r in rows if r['grid']==g]
        print(delta/48,g,*(sum(r[k] for r in v)for k in ('gaps','cleared_gaps','new_gaps','later','undersupply_even_at_998','enough_even_at_1002')),max(r['max_shift_ms']for r in v),flush=True)
with tempfile.TemporaryDirectory() as tmp:
    exe=Path(tmp)/'prefix'
    subprocess.run([os.getenv('CC','clang'),'-std=c11',*shlex.split(os.getenv('GRID_CFLAGS','-O3')),
        '-I',repo/'Driver','-I',repo/'Sources/MicAudio/include',here/'prefix.c','-lm','-o',exe],check=True)
    (dest/'startup-prefix.csv').write_bytes(subprocess.check_output([exe]))
stock=trial(0)
allrows=list(summary(stock,stock,0))
show(allrows,0)
with ThreadPoolExecutor(max_workers=2)as pool:
    ds=(48,120,240,360,480,720,960)
    for d,r in zip(ds,pool.map(trial,ds)):
        summaryrows=list(summary(r,stock,d))
        allrows+=summaryrows
        show(summaryrows,d)
with (dest/'startup-bounds.csv').open('w',newline='')as f:
    w=csv.DictWriter(f,fieldnames=list(allrows[0]),lineterminator='\n')
    w.writeheader();w.writerows(allrows)

