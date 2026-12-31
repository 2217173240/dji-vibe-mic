from pathlib import Path
from urllib.parse import urlsplit
import csv,json,re,unicodedata,hashlib,collections
root=Path('../evidence')
def verify(k):
 r=next(x for x in read('pdf-index.csv') if x['key']==k)
 assert hashlib.sha256(Path('web',k).read_bytes()).hexdigest()==r['sha256']
 return r
def emit(name,rows):
 p=root/'data'/name
 with p.open('w',encoding='utf-8-sig',newline='') as target:
  w=csv.DictWriter(target,fieldnames=list(rows[0]),lineterminator='\n')
  w.writeheader();w.writerows(rows)
 print(p,len(rows))
def read(name):
 return list(csv.DictReader((root/name).open(encoding='utf-8-sig')))
