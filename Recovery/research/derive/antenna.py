from pathlib import Path
from math import log10
import csv,re
root=Path('../evidence')
docs={row['key'].split('-')[-1][:-4]:row for row in csv.DictReader((root/'pdf-index.csv').open(encoding='utf-8-sig'))}
specs=[('7718313','内置',3,'0','≥30',3),('7718395','内置',3,'0.5','≥30',3),('8751342','单极，SMD',2,'1.29','40',1),('8916015','IFA',3,'0.73','≥40',3),('8915541','PIFA，弹片和 LDS',2,'2.19/2.35','≥30',1)]
out=[];features=[]
for lookup,kind,sw,nominal,stated,page in specs:
 rec=docs[lookup]
 src=Path('txt',rec['key'][:-4]+'.txt').read_text().split('\f')
 m=rec['model'];k=0
 assert '50ohm' in src[page-1] and 'Linear' in src[page-1]
 for j,pg in enumerate(src,1):
  if 'RX_BT_ANT1' in pg and j==3:k=1
  for line in pg.splitlines():
   a=line.split()
   if len(a) not in (3,4) or not re.fullmatch(r'(?:2\.\d+E\+09|2[45]\d{2}(?:000000)?)',a[0]):continue
   mhz=round(float(a[0]) / (1000000 if float(a[0])>1e6 else 1))
   if m in ('DMMT01','DMMR01'):eff,db=a[1].strip('%'),a[2]
   elif m=='DMMT03':eff,db=a[1].strip('%'),''
   else:eff,db=a[2].strip('%'),a[1]
   gain=a[-1]
   if db:
    assert abs(10**(float(db)/10)*100-float(eff)) < .58,(line,eff)
   out.append(dict(model=m,path='ANT'+str(k) if m=='DMMR03' else 'single',frequency_MHz=mhz,eff_percent=eff,eff_dB_printed=db,eff_dB_from_percent='%.4f'%(10*log10(float(eff)/100)),gain_dB_as_listed=gain,in_nominal_band=int(2400<=mhz<=2483.5),antenna=kind,VSWR_limit=sw,ohm=50,polarization='linear',stated_eff_percent=stated,declared_gain_dBi=nominal.split('/')[k],datasheet=lookup,pdf_page=j,url=rec['url']+'#page='+str(j),sha256=rec['sha256']))
 for ant in (['ANT0','ANT1'] if m=='DMMR03' else ['single']):
  xx=[x for x in out if x['model']==m and x['path']==ant]
  assert [x['frequency_MHz']for x in xx]==list(range(2400,2490 if m=='DMMR03' else 2510,10)),(m,ant,xx)
  xx=[x for x in xx if x['in_nominal_band']]
  gains=[float(x['gain_dB_as_listed'])for x in xx];effs=[float(x['eff_percent'])for x in xx]
  features.append([m,ant,min(gains),max(gains),min(effs),max(effs)])
assert len(out)==62
with (root/'data/antenna.csv').open('w',encoding='utf-8-sig',newline='') as f:
 w=csv.DictWriter(f,fieldnames=list(out[0]),lineterminator='\n');w.writeheader();w.writerows(out)
print('sweep rows',len(out),'in band',sum(x['in_nominal_band'] for x in out))
for v in features:print(*v)
