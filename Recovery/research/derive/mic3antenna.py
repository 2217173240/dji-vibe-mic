from tables import *
book={x['key']:x for x in read("pdf-index.csv")}
grid=[]
for key,model in [('DMT03-Test-Report-8295703','DMT03'),('DMR03-Test-Report-8299508','DMR03')]:
 source=book[key+'.pdf']
 pages=Path('txt',key+'.txt').read_text().split('\f')
 for p in [3,4]:
  for l in pages[p-1].splitlines():
   a=l.strip().replace('MHz','').replace('%','').split()
   if len(a)not in (3,5) or not a[0].isnumeric() or not 2400<=int(a[0])<=5850:continue
   f=int(a[0])
   assert (model=='DMT03' and len(a)==3) or (model=='DMR03' and len(a)==5)
   for u in range(0,len(a)//2):
    path='TX' if model=='DMT03'else 'ANT'+str(u)
    eff=float(a[1+2*u]); gain=float(a[2+2*u])
    band=next((s for s,lo,hi in [('2400–2483',2400,2483),('5150–5350',5150,5350),('5470–5725',5470,5725),('5725–5850',5725,5850)] if lo<=f<=hi),'')
    if f==5725:band='边缘 5725'
    grid.append(dict(model=model,path=path,frequency_MHz=f,declared_band_MHz=band,eff_percent=eff,gain_dB_as_listed=gain,
        under_30pct=int(eff<30),stated_eff_percent='≥30',antenna='IFA',VSWR_limit=3,ohm=50,polarization='linear',
        source=source['key'],pdf_page=p,url=source['url']+'#page='+str(p),sha256=source['sha256']))
assert len(grid)==78
for ant in ['TX','ANT0','ANT1']:
 points=[x for x in grid if x['path']==ant]
 assert len({x['frequency_MHz'] for x in points})==26
 assert any(x['frequency_MHz']==2430 for x in points)==(ant=='TX')
 for low,high in [(2400,2483),(5150,5350),(5470,5850)]:
  crop=[x['eff_percent']for x in points if low<=x['frequency_MHz']<=high]
  print(ant,low,len(crop),min(crop),max(crop))
emit("antenna-mic3.csv",grid)
