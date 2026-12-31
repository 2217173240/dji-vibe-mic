import sys
from pathlib import Path
from playwright.sync_api import sync_playwright
from urllib.parse import urlsplit,unquote
import fitz,collections
rs=Path(sys.argv[1]).resolve()
errs=[];requested=[]
with sync_playwright()as w:
 b=w.chromium.launch(executable_path='/usr/bin/chromium',headless=True,args=['--disable-dev-shm-usage'])
 p=b.new_page(viewport={'width':1440,'height':992},locale="zh-CN")
 p.on('pageerror',lambda e:errs.append(str(e)))
 p.on('request',lambda e:requested.append(e.url))
 p.set_content((rs/'硬件图纸与PDF原文.html').read_text())
 p.evaluate('document.fonts.ready')
 assert p.locator('#hits').inner_text()=='84 条结果'
 p.fill('#keywords','磁铁 DMMT02')
 assert p.locator('#hits').inner_text()=='1 条结果'
 p.fill('#keywords','DMMR01 内部')
 assert p.locator('article:visible').count()>0
 p.click('#clear');p.select_option('#scope',value='catalog');assert p.locator('#hits').inner_text()=='238 条结果'
 p.fill('#keywords','DMMT01 7718363');assert p.locator('article:visible').count()==1
 p.click('#clear');p.select_option('#scope',value='points')
 links=p.locator('article h3 a').evaluate_all('aa=>aa.map(x=>x.getAttribute("href"))')
 assert len(links)==322
 print('Local targets',len(links),flush=True)
 for href in links:
  u=urlsplit(href)
  assert not u.scheme and not u.netloc and u.path.startswith('public-pdf/')
  fn=(rs/unquote(u.path)).resolve()
  assert fn.is_file()and fn.is_relative_to(rs/'public-pdf') and fn.suffix=='.pdf'
  with fitz.open(fn)as f:
    assert 1<=int(u.fragment.split('=')[-1])<=len(f)
 for width in [1440,375,320]:
  p.set_viewport_size({'width':width,'height':920})
  assert p.evaluate('document.documentElement.scrollWidth <= innerWidth')
 print('No network on load',not requested,'errors',errs)
 assert not requested and not errs
 b.close()
