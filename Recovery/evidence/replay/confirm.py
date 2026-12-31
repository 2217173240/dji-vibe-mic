"""Compare the v2.0.2 release and the #24 candidate on exact synthesized report streams."""
import csv,io,subprocess,os,sys
from pathlib import Path
from collections import defaultdict
work=Path(__file__).resolve().parent
before,after,out=(Path(s).resolve() for s in sys.argv[1:])
out.mkdir(parents=True,exist_ok=True)
def run(mode,src):
    return subprocess.check_output(['bash',str(work/'check.sh'),str(src)],env={**os.environ,'MODE':mode},text=True)
def table(s):return list(csv.DictReader(io.StringIO(s)))
def aggregate(a,b):
    assert len(a)==len(b)==3024
    records=defaultdict(lambda: [0]*7)
    for x,y in zip(a,b):
        for k in 'pace order delay beat position device valid observed expected'.split(): assert x[k]==y[k]
        yes=x['expected']!='nil'
        assert int(x['calls'])<=1 and int(y['calls'])<=1
        assert y['action']==x['expected'] and int(y['calls'])==int(yes)
        assert x['action']==x['beat'] and int(x['calls'])==1
        rec=records[x['pace'],x['beat'],x['delay']]
        for i,n in enumerate([1,not yes,yes,not yes and x['action']!='nil',not yes and y['action']!='nil',
                              yes and x['action']==x['beat'],yes and y['action']==y['beat']]):rec[i]+=int(n)
    with (out/'confirmation.csv').open('w',newline='')as f:
        w=csv.writer(f,lineterminator='\n')
        w.writerow('pace slot saved_delay_ms trials before_slot in_slot old_false_confirm new_false_confirm old_correct_confirm new_correct_confirm'.split())
        for k,v in sorted(records.items(),key=lambda kv:(*kv[0][0:2],int(kv[0][2]))):w.writerow([*k,*v])
    print('confirmation',*[sum(r[i]for r in records.values())for i in range(7)])
if __name__=='__main__':
    aggregate(table(run('Early',before)),table(run('Early',after)))
    for mode,file in [('Exercise','recovery-wire'),('Sweep','recovery-grid')]:
        data=run(mode,before)
        (out/(file+'.csv')).write_text(data)
        r=table(data)
        if mode=='Sweep':
            assert sum(int(x['tested']) for x in r)==1221480
            assert all(int(x['early'])==int(x['missed'])==0 for x in r)
        else:
            assert len(r)==594
            assert all((x['pulses']=='1' if x['kind']=='practice'else bool(x['actions']))==(int(x['shift'])>=int(x['scenario']=='later')) for x in r)
        print(file,len(r))
