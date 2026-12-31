"""Evaluate one counterfactual change to startup, in a throw-away directory only."""
import sys,tempfile,subprocess,os,csv,statistics,io
from pathlib import Path
replay=Path(__file__).resolve().parent
root=Path(sys.argv[1]).resolve()
dest=Path(sys.argv[2]).resolve() if len(sys.argv)>2 else replay.parent/'data'
dest.mkdir(parents=True,exist_ok=True)
header=(root/'Driver/Buffer.h').read_text()
lead='uint64_t lead = available > burst ? available - burst : 0;'
assert header.count(lead)==1
altered=header.replace(lead,lead+'''
        // Hypothesis. An uneven queue may precede a larger burst.
        if (burst && burst < Prime && available % burst != 0)
            lead = available - Prime;''')
def run(header,p):
    (p/'Buffer.h').write_text(header)
    cmd=[os.getenv("CC","clang"),"-O3","-std=c11","-I",str(p),"-I",str(root/'Sources/MicAudio/include')]
    subprocess.run(cmd+[str(replay/'startup-grid.c'),"-lm","-o",str(p/"probe")],check=True)
    raw=subprocess.check_output([str(p/'probe')],text=True)
    return list(csv.DictReader(io.StringIO(raw)))
with tempfile.TemporaryDirectory()as d:
    live=run(header,Path(d))
    experimental=run(altered,Path(d))
assert len(live)==len(experimental)==12000
diff={}
for a,b in zip(live,experimental):
    assert all(a[k]==b[k] for k in ['family','seed','render','delay_ms','phase'])
    diff.setdefault((a['family'],a['delay_ms']),[]).append((a,b))
rows=[]
for (family,delay),pairs in sorted(diff.items(),key=lambda v:tuple(map(int,v[0]))):
    latency=[int(b['first'])-int(a['first']) for a,b in pairs]
    def count(key,col):
        return sum(int(p[col][key])>0 for p in pairs)
    def total(key,col):
        return sum(int(p[col][key]) for p in pairs)
    rows.append(dict(family=family,delay_ms=delay,trials=len(pairs),stock_runs_with_gaps=count('zeros',0),
        alt_runs_with_gaps=count('zeros',1),stock_missing_samples=total('zeros',0),alt_missing_samples=total('zeros',1),
        new_gaps=sum(int(a['zeros'])==0 and int(b['zeros'])>0 for a,b in pairs),
        stock_skip_est=total('skip_est',0),alt_skip_est=total('skip_est',1),
        extra_start_runs=sum(x>0 for x in latency),delay_mean_ms=round(statistics.mean(latency)/48,5),
        delay_max_ms=round(max(latency)/48,5)))
with (dest/'startup-alt.csv').open('w',newline='')as f:
    w=csv.DictWriter(f,fieldnames=list(rows[0]),lineterminator='\n')
    w.writeheader();w.writerows(rows)
for i in range(10):
    g=[s for s in rows if int(s['family'])==i]
    print(i, *(sum(x[k] for x in g) for k in ('stock_runs_with_gaps','alt_runs_with_gaps','new_gaps','extra_start_runs')),round(max(x['delay_max_ms']for x in g),2))

