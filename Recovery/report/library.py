import sys
from base import *
from urllib.parse import quote
import fitz
location=Path(sys.argv[1]).resolve()
out=location/'public-pdf'
out.mkdir(exist_ok=True)
paths={}
full={}
for k,r in pdf.items():
    dst=out/(k if k.endswith('.pdf')else k+'.pdf')
    assert dst.is_file() and dst.stat().st_size==int(r['bytes'])
    assert hashlib.sha256(dst.read_bytes()).hexdigest()==r['sha256']
    paths[k]='public-pdf/'+quote(dst.name)
    if r['sha256'] not in full:
        with fitz.open(dst)as p:
            assert len(p)==int(r['pages'])
        full[r['sha256']]=dst
dest=location/'硬件图纸与PDF原文.html'
def li(path,title):
    return f'<a href="{esc(path)}" target="_blank" rel="noreferrer noopener">{esc(title)}</a>'
def group(key,site,model,section,desc,pages,detail,orig,digest):
    num=next(iter(re.findall(r'\d+',pages)),None)or '1'
    assert 0<int(num)<=int(pdf[key]['pages'])
    return f'''<article data-group="{esc(section)}"><div class="eyebrow">{esc(model or '参考资料')}　 /　 {esc(site)}　 /　 {esc(section)}</div>
    <h3>{li(paths[key]+'#page='+num,desc)}</h3>
    <div class="fine">{esc(detail)}</div><p class="note">{esc(pages)}　·　<code>{esc(key)}</code></p>
    <div class="links">{li(paths[key]+'#page='+num,'本地 PDF ↗')}　 {a(orig,'在线原文 ↗')}</div>
    <details><summary>SHA-256</summary><code>{digest}</code></details></article>'''
cards=[]
for r in D['drawings']:
    key=r['source']
    cards.append(group(key,pdf[key]['source'],r['model'],r['type'],r['detail'],'第 '+r['pages']+' 页',r['limit'],r['url'],r['sha256']))
allcards=[]
for k,r in sorted(pdf.items(),key=lambda item:(not item[0].startswith('dji-'),item[1]['model'],item[0])):
    allcards.append(group(k,r['source'],r['model'],r['kind'],r['name'],'第 1 页 / 共 '+r['pages']+' 页',('与 '+r['same_as']+' 内容相同'if r['same_as']else ''),r['url'],r['sha256']))
totalsize=sum(f.stat().st_size for f in full.values())/1024/1024
docstring=f'''<!doctype html><html lang="zh-CN"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<meta name="referrer" content="no-referrer"><meta http-equiv="Content-Security-Policy" content="default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; base-uri 'none'; form-action 'none'">
<title>DJI Mic 本地资料库</title><style>{(root/'main.css').read_text()}
main{{width:min(96%,1100px)}}.hero{{margin:20px 0}}.shelf{{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(330px,100%),1fr));gap:12px;margin:16px 0}}.shelf[hidden],article[hidden]{{display:none}}article,.searchbar{{background:white;border-radius:6px;padding:18px 21px;min-width:0;overflow-wrap:anywhere}}article h3{{font-size:16px;margin:6px 0}}article .eyebrow{{font-size:11px;margin:0;letter-spacing:.03em}}.links{{font-size:13px}}details{{font-size:12px;color:var(--mid);margin-top:9px}}.searchbar{{position:sticky;top:0;display:flex;gap:9px;align-items:center;flex-wrap:wrap;box-shadow:0 2px 10px #132d4020}}.searchbar input{{flex:1;min-width:144px}}.searchbar span{{font-size:12px}}@media(max-width:580px){{.searchbar{{padding:9px}}.hero h1{{font-size:24px}}.searchbar button{{display:none}}}}
</style></head><body><main>
<section class="hero"><div class="eyebrow">DJI MIC　 /　 2026.12.31　 /　 本地资料</div><h1>硬件图纸与 PDF 原文</h1>
<p>84 个图纸与证据定位点。238 条 PDF 来源按内容去重为 233 份，7,652 页，约 {totalsize:.0f} MiB。点击标题查本地原文。若阅读器忽略起始页，请按卡片的文件页码定位。</p></section>
<p>本地检索依赖相邻的 <code>public-pdf</code> 目录。文件来自公开下载或公开展品镜像，权利归原持有人。官方配件图、整机照片与器件参考电路不能相互替代。</p>
<div class="searchbar"><select aria-label="资料范围" id="scope"><option value="points">图纸与证据定位</option><option value="catalog">全部 PDF</option></select>
<input id="keywords" type="search" aria-label="检索" placeholder="DMMR01 内部、磁铁、标准或报告号">
<button id="clear">清空</button><span id="hits" aria-live="polite"></span></div>
<section class="shelf" id="points">{''.join(cards)}</section><section class="shelf" id="catalog">{''.join(allcards)}</section>
<script>const q=document.getElementById("keywords"),s=document.getElementById("scope");
function update(){{let n=0, words=q.value.toLowerCase().trim().split(/\\s+/).filter(Boolean);
for(const section of document.querySelectorAll(".shelf")){{section.hidden=section.id!==s.value;
if(section.hidden)continue;
for(const card of section.children){{const t=card.textContent.toLowerCase();card.hidden=words.some(w=>!t.includes(w));if(!card.hidden)n++}}}}
document.getElementById("hits").textContent=n+" 条结果"}}q.oninput=update;s.onchange=update;document.getElementById('clear').onclick=()=>{{q.value='';update();q.focus()}};update()</script>
</main></body></html>'''
assert dest.read_text(encoding='utf8')==docstring
assert (location/'PDF-SHA256SUMS').read_text(encoding='utf8')==(''.join(f"{r['sha256']}  {paths[k]}\n"for k,r in pdf.items()))
print(dest.name,len(cards),len(allcards),len(full),totalsize)
