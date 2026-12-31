from playwright.sync_api import sync_playwright
from pathlib import Path
import fitz,sys,csv,re
from PIL import Image,ImageOps,ImageDraw
e=Path(__file__).resolve().parent.parent/'evidence'
r=Path(sys.argv[1]).resolve()
r.mkdir(parents=True,exist_ok=False)
out=r/'DJI-Mic-Engineering-20261231.pdf'
issues=[]; outside=[]
with sync_playwright()as w:
 browser=w.chromium.launch(executable_path='/usr/bin/chromium',headless=True, args=['--disable-dev-shm-usage'])
 p=browser.new_page(viewport={'width':1440,'height':980},locale='zh-CN',accept_downloads=True)
 p.on("pageerror",lambda error:issues.append(str(error)))
 p.on("request",lambda req: outside.append(req.url) if not req.url.startswith('file:')else None)
 p.set_content((e/'index.html').read_text())
 p.evaluate('document.fonts.ready')
 p.emulate_media(media='print')
 s=p.locator('.sheet').evaluate_all('''nodes=>nodes.map(a=>{const {height,width,bottom}=a.getBoundingClientRect(),f=a.querySelector('footer'),c=a.querySelector('.content');return [a.id,Math.round(bottom-38-c.getBoundingClientRect().bottom-f.getBoundingClientRect().height),a.scrollHeight-a.clientHeight,a.scrollWidth-a.clientWidth]})''')
 print('page free px', [row[1] for row in s]);print('overflow', [row for row in s if any(row[2:])])
 p.pdf(path=str(out),format='A4',print_background=True,prefer_css_page_size=True,tagged=True,outline=True)
 p.emulate_media(media='screen')
 p.locator('#explore').scroll_into_view_if_needed()
 assert p.locator('#catalog').input_value()=='drawings'
 assert p.locator('#rows tbody tr').count()==24
 p.fill('#search','DMMT02 磁铁');assert p.locator('#rows tbody tr').count()==1
 with p.expect_download(timeout=3000) as dl:
  p.click('#export')
 assert dl.value.suggested_filename=='drawings-selection.csv'
 assert list(csv.reader(open(dl.value.path(),encoding='utf-8-sig')))[1][0]=='DMMT02'
 p.click('#clear')
 p.click('#next');assert '25–48'in p.locator('#count').inner_text()
 p.click('#prev')
 p.select_option('#catalog',value='pdf-index');p.fill('#search','7718314')
 assert p.locator('#rows tbody tr').count()==1
 p.fill('#search','xxxNOHIT');assert p.locator('#rows tbody tr').count()==0
 p.click('a[data-file=antenna-mic3]')
 assert '78 条'in p.locator('#count').inner_text()
 assert '92.24'in p.locator('#rf').inner_text()
 assert '1 ms' in p.locator('#decision').inner_text()
 p.fill('#button','6550');assert '通过'in p.locator('#decision').inner_text()
 p.fill('#valid','6720');assert '170'in p.locator('#decision').inner_text()
 p.fill('#distance','0');assert '请输入'in p.locator('#rf').inner_text()
 p.fill('#hold','110');assert '100.0%'in p.locator('#samples').inner_text()
 p.fill('#amp','0.95');assert '0.95536'in p.locator('#gain').inner_text()
 p.fill('#ppm','-2000');assert '−120' in p.locator('#clock').inner_text() or '-120'in p.locator('#clock').inner_text()
 p.click('#reset');assert '92.24'in p.locator('#rf').inner_text()
 assert p.locator('#saveDraft').is_disabled()
 p.check('#real')
 p.fill('#short','1');p.fill('#unplug','0');p.fill('#replug','1')
 p.select_option('#vol',value='up');p.select_option('#hotkeys',value='no')
 p.fill('#firm','trial');assert p.locator('#saveDraft').is_disabled()
 p.fill('#firm','02.03.17.00')
 assert 'Count match: yes' in p.locator('#draft').inner_text()
 assert 'not tested' in p.locator('#draft').inner_text()
 p.fill('#unplug','1')
 assert 'Count match: no' in p.locator('#draft').inner_text()
 p.select_option('#queued',value='yes')
 assert '停止'in p.locator('#assessment').inner_text()
 p.click('#clearField');assert p.locator('#saveDraft').is_disabled()
 assert p.locator('#draft').text_content()=='' and p.locator('#short').input_value()==''
 p.select_option('#jump',value='p1')
 for w0 in [320,375,768,834,1440]:
  p.set_viewport_size({'width':w0,'height':880})
  over=p.evaluate('Math.max(document.body.scrollWidth,document.documentElement.scrollWidth)-innerWidth')
  print('vw',w0,'x_overflow',over)
  assert over==0
  if over>0:
   print(p.locator('body>*,.sheet,.tool,.hero,nav .wrap,.filter,.pager,.card').evaluate_all('nodes=>nodes.filter(a=>a.scrollWidth>a.clientWidth+2).map(a=>[a.id,a.className,a.scrollWidth-a.clientWidth])')[:25])
  if w0==375:p.screenshot(path=str(r/'mobile.png'))
  if w0==1440:
   p.screenshot(path=str(r/'desktop.png'))
   p.locator('#calculate').screenshot(path=str(r/'calculator.png'))
 if issues:print('errors',issues)
 if outside:print('network',outside)
 assert not issues and not outside
 browser.close()
pdf=fitz.open(out)
print('pages',len(pdf),'links',sum(len(x.get_links())for x in pdf))
contact=Image.new('RGB',(5*231,((len(pdf)+4)//5)*330),'#d2dde1')
missing=[]
for i,q in enumerate(pdf):
 txt=q.get_text()
 if 'DJI Vibe Mic' not in txt or not re.search(r'\b\d\d\s*/\s*18',txt):missing.append(i+1)
 pix=q.get_pixmap(matrix=fitz.Matrix(1.4,1.4))
 img=Image.frombytes('RGB',(pix.width,pix.height),pix.samples)
 img.save(r/f'pg-{i+1}.png')
 contact.paste(ImageOps.contain(img,(222,320)),(5+231*(i%5),4+330*(i//5)))
contact.save(r/'overview.png')
print('footer missing',missing)


assert not missing and len(pdf)==18
