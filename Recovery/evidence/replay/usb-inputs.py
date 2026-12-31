"""Generate only synthetic normal-pace USB Practice v1 inputs, never key events."""
import json,sys
from pathlib import Path
dest=Path(sys.argv[1])
cases=[]
def add(label,events,expected):
    downs=[];ups=[]
    held=False
    for t,active,delay in events:
        if active is None:held=False;continue
        if held!=active:
            (downs if active else ups).append(t)
            held=active
    cases.append(dict(id=label,events=[dict(ms=t,kind="connect" if a is None else "report",
                    **({} if a is None else dict(usages=[233] if a else [],delayMs=d))) for t,a,d in events],
                    downMs=downs,upMs=ups,practiceMs=expected))
connect=(0,None,0)
for age in (0,1,17,49,50,109,110,149,150,168,169,170,171,199):
    for held in (0,1,2,5,20,109,110,450,549,550,698,699,700,701,930):
        for down in (989,990,991,1001):
            end=down+held
            add(f"delay-{age}-hold-{held}-press-{down}",[connect,(down,True,age),(end,False,age)],
                [end+age] if down>990 and held<700 and age<170 else [])
for delayed in (0,1,20,49,50,168,169,170):
    add(f"queued-both-{delayed}",[connect,(1000,True,delayed),(1001,False,max(delayed-1,0))],
        [max(1001,1000+delayed)] if delayed<170 else [])
for down in range(540,2361):
    for delay in (0,1,18,110,169,170):
        # First pulse cannot be undone by a later, rejected confirmation.
        windows=[range(550,1050),range(1200,1700),range(1850,2350)]
        ok=delay<170 and any(down in r and down+delay in r for r in windows)
        add(f"dual-{down}-{delay}",[connect,(1000,True,0),(1001,False,0),(1000+down,True,delay),
                                    (1001+down,False,delay)],[1001]+([1001+down+delay] if ok else []))
assert len(cases)==len({x['id'] for x in cases})
dest.write_text(json.dumps({"version":1,"cases":cases},separators=(',',':'))+'\n')
print("Generated",len(cases),"synthetic USB cases")

