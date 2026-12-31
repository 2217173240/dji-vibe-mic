from rf import *
bands=[]
def dataBy(k):
 return [x for x in power if x['report']==k and x['path']!='ANT1']
def put(k,p,x,metric,val,low='',high=''):
 bands.append(dict(model=x['model'],radio=x['radio'],path=x['path'],frequency_MHz=x['frequency_MHz'],
  metric=metric,bandwidth_MHz=val,edge_L_MHz=low,edge_R_MHz=high,**record(k,p)))
for k,ref,subset,obw,db,ch in [(7718321,7718321,0,31,37,6),(7718326,7718321,6,11,5,6),(7718326,7718321,12,55,52,3),(7718408,7718408,0,34,28,6),(7718408,7718408,6,78,75,3)]:
 for j,x in enumerate(dataBy(ref)[subset:subset+ch]):
  for first,metric in [(obw,'OBW 99%'),(db,'20 dB' if k==7718321 else '6 dB')]:
   p=first+j
   s=lines(k,p)
   hit=[q.split() for q in s if re.fullmatch(r'24[048]\d\.000000 [01-9]\.\d{6} .* 2\d{3}\.\d+ 2\d{3}\.\d+',q)]
   assert len(hit)==1,(k,p,[y for y in s if y.startswith('24')][:1])
   hz,val,*_,low,high=hit[0]
   assert int(float(hz))==int(x['frequency_MHz']) and abs(float(high)-float(low)-float(val))<2e-6
   put(k,p,x,metric,val,low,high)
for k,p in [(8751235,48),(8751483,57),(8751486,46),(8915895,50),(8915960,40),(8915967,46),(8915548,42),(8915549,37)]:
 rows=dataBy(k)
 measures=[]
 for line in lines(k,p):
  m=re.search(r'(2402|244[01]|2480) (?:[23]?DH5 )?([01]) (\d+\.\d+) ',line)
  if m:measures.append(m.groups())
 assert len(measures)==len(rows)*2,(k,len(measures))
 for j,(hz,port,v) in enumerate(measures):
  r=rows[j%len(rows)]
  assert hz==r['frequency_MHz'] and (r['path']=='single' or r['path']=='ANT'+port)
  put(k,p,r,'OBW 99%' if j<len(rows) else ('20 dB' if k in (8751235,8915895) else '6 dB'),v)
print("N pairs",len(bands)//2)
emit('bandwidth.csv',bands)
