from tables import *
from scan import *
idx={int(x['key'][-11:-4]):x for x in read('pdf-index.csv') if re.search(r'-\d{7}\.pdf$',x['key'])}
used=set()
def record(k,p):
 x=idx[k]
 if k not in used:
  verify(x['key'])
  used.add(k)
 return dict(report=k,pdf_page=p,url=x['url']+'#page='+str(p),sha256=x['sha256'])
power=[]
for k,p,modes,uncpage in [
 (7718321,18,['BR · GFSK','EDR · 8DPSK','LE 1M','LE 2M','2.4G SDR'],7),
 (7718408,16,['LE 1M','LE 2M','2.4G SDR'],7),
 (8751235,59,['BR · GFSK','EDR · π/4 DQPSK','EDR · 8DPSK'],6),
 (8751483,64,['LE 1M','LE 2M'],6),
 (8751486,51,['2.4G proprietary'],6),
 (8915895,61,['BR · GFSK','EDR · π/4 DQPSK','EDR · 8DPSK'],7),
 (8915967,53,['LE 1M','LE 2M'],6),
 (8915960,45,['2.4G SDR'],6),
 (8915548,49,['LE 1M','LE 2M'],7),
 (8915549,42,['2.4G SDR'],7)]:
 model=idx[k]['model']
 isdual=model=='DMMR03'
 entries=[]
 for s in lines(k,p):
  if 'Maximum Power Spectral' in s or 'Maximum PSD' in s:break
  a=re.search(r'(2402|2480|244[01])(?:\.0)? (?:([23]?DH5) )?(\d+\.\d+)(?: (\d+\.\d+))?',s)
  if not a:continue
  hz,packet,val,other=a.groups()
  if k<8000000:
   assert abs(float(other)-10**((float(val)-30)/10))<.0001,(k,s)
  path=[('ANT0',val),('ANT1',other)] if isdual else [('single',val)]
  assert all(float(v)>0 for _,v in path)
  entries.append((hz,packet,path))
 assert len(entries)==len(modes)*3,(k,entries)
 uncertainty='0.99' if k<8000000 else '0.75' if k<8800000 else '0.4'
 assert re.search(r'±\s*'+re.escape(uncertainty)+r'\s*dB',pdf(k)[uncpage-1])
 for j,(hz,packet,path) in enumerate(entries):
  mode=modes[j//3]
  assert int(hz)==[2402,(2441 if mode.startswith(('EDR','BR')) else 2440),2480][j%3]
  for ant,v in path:
   power.append(dict(model=model,radio=mode,path=ant,packet=packet or '',frequency_MHz=hz,conducted_peak_dBm=v,
          derived_peak_mW=round(10**(float(v)/10),5),reported_uncertainty_plusminus_dB=uncertainty,
          uncertainty_page=uncpage,**record(k,p)))
emit('conducted.csv',power)
sar=[]
for k,n,d,ref,vals in [
 (7718316,5,0,5,[('Bluetooth','1.16',''),('2.4GHz SDR','1.50','')]),
 (7718413,5,5,5,[('Bluetooth LE','0.21','0.31'),('2.4GHz SDR','0.41','0.91')]),
 (8751485,3,5,32,[('SRD 2.4G','0.22',''),('BT','0.32','')]),
 (8915554,3,0,33,[('2.4G SDR','1.06','0.50'),('BLE','0.40','0.16')]),
 (8915972,3,0,33,[('2.4G SDR','1.36','0.56'),('BT','1.34','0.57')])]:
 model=idx[k]['model']
 for mode,b,l in vals:
  assert ' '.join([mode,b]+([l] if l else [])) in lines(k,n)
  sar.append(dict(model=model,radio=mode,body_max_W_per_kg=b,body_separation_mm=d,limb_10g_max_W_per_kg=l,
             limb_separation_mm=0 if l else '',spacing_page=ref,**record(k,n)))
emit('sar.csv',sar)
for m in sorted(set(x['model']for x in power)):
 print(m,len([x for x in power if x['model']==m]),max(float(x['conducted_peak_dBm']) for x in power if x['model']==m))
