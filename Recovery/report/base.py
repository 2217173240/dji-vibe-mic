from pathlib import Path
from html import escape as esc
from collections import defaultdict,Counter
import datetime,csv,json,math,statistics,os,hashlib,re
root=Path(__file__).parent.resolve()
E=root.parent/'evidence'
def read(p):
    with p.open(encoding='utf-8-sig',newline='') as f:return list(csv.DictReader(f))
D={p.stem:read(p)for p in [E/'pdf-index.csv',*sorted((E/'data').glob('*.csv'))]}
pdf={x['key']:x for x in D['pdf-index']}
web={x['key']:x for x in D['web-index']}
git='https://github.com/Misakago/dji-vibe-mic'
tag='19cae4f2bf710b5c840a35df827162d86387ea44'
def a(url,title):
    assert url.startswith(('https://','http://','#')),url
    return f'<a href="{esc(url,quote=True)}"'+(' rel="noreferrer noopener" target="_blank"' if not url.startswith('#') else '')+f'>{esc(str(title))}</a>'
def src(path,title,commit=tag):
    return a(f'{git}/blob/{commit}/{path}',title)
def pr(n,title='',extra=''):
    return a(f'{git}/pull/{n}{extra}',title or f'#{n}')
def ci(n,run):
    return a(f'{git}/actions/runs/{run}',f'#{n} CI')
def issue(n,comment,title=''):
    return a(f'{git}/issues/{n}'+(f'#issuecomment-{comment}' if comment else ''),title or f'Issue #{n}')
def webref(k,title):return a(web[k]['url'],title)
def doc(k,title,page=1):
    if k in pdf: key=k
    else:
        cand=[s for s in pdf if s.endswith(str(k)+'.pdf')]
        assert len(cand)==1,(k,cand)
        key=cand[0]
    assert int(pdf[key]['pages'])>=page
    return a(pdf[key]['url'].split('#')[0]+f'#page={page}',title)
def csvref(k,title=''):
    assert k in D,k
    return '<a href="#explore" data-file="'+k+'" class="screen">'+(title or k+'.csv')+'</a><span class="paper">'+(title or k+'.csv')+'</span>'
def refs(*items):
    return '<div class="refs"><b>查证</b>'+'　·　'.join(items)+'</div>'
def stats(*rows):return '<div class="stats s'+str(len(rows))+'">'+''.join(f'<div><b>{v}</b><span>{t}</span></div>' for v,t in rows)+'</div>'
def table(header,rows,widths=[],tight=False):
    h=header.split('|')if isinstance(header,str)else header
    if widths:assert sum(widths)==100 and len(widths)==len(h)
    col='<colgroup>'+''.join(f'<col style="width:{s}%">'for s in widths)+'</colgroup>'if widths else ''
    def cells(tag,values):
        if isinstance(values,str):values=values.split('|')
        assert len(values)==len(h),(h,values)
        if tag=='td':
            return '<tr>'+''.join(f'<td data-label="{esc(name)}"><div>{x}</div></td>'for name,x in zip(h,values))+'</tr>'
        return '<tr>'+''.join(f'<{tag}>{x}</{tag}>' for x in values)+'</tr>'
    return '<div class="table-scroll"><table'+(' class="tight"'if tight else '')+'>'+col+'<thead>'+cells('th',h)+'</thead><tbody>'+''.join(cells('td',r) for r in rows)+'</tbody></table></div>'
def info(text,warn=False):
    return f'<div class="{"caution" if warn else "info"}">{text}</div>'
def formula(text):return '<div class="formula">'+esc(text)+'</div>'
def cols(one,two):return f'<div class="columns"><div>{one}</div><div>{two}</div></div>'
def heading(title,para):return f'<h3>{title}</h3><p>{para}</p>'
pages=[]
def sheet(group,short,title,lead,body):
    n=len(pages)+1
    t='' if n==1 else f'<div class="eyebrow">{group}</div><h2>{title}</h2><div class="lead">{lead}</div>'
    pages.append((short, f'''<section id="p{n}" class="sheet"><header><b>DJI MIC　 /　 ENGINEERING NOTES</b><span>独立工程核验　 ·　 2026.12.31</span></header>
    <div class="content">{t}{body}</div>
    <footer><span>DJI Vibe Mic　 /　{short}</span><span>v2.0.2　 ·　 19cae4f　　 <strong>{n:02d} / @TOTAL</strong></span></footer></section>'''))
ink='#142e42';green='#00766b';orange='#b05419';gray='#4d6470';blue='#3b6fa3';grid='#dbe5e6'
def svg(size,body,caption):
    return f'<figure><svg role="img" aria-label="{esc(caption)}" xmlns="http://www.w3.org/2000/svg" viewBox="0 0 650 {size}">{body}</svg><figcaption>{caption}</figcaption></figure>'
def line(x,y,x1,y1,color=grid,w=1,dash=''):
    return f'<line x1="{x:.2f}" y1="{y:.2f}" x2="{x1:.2f}" y2="{y1:.2f}" stroke="{color}" stroke-width="{w}" stroke-dasharray="{dash}"/>'
def rect(x,y,w,h,color,r=3):
    return f'<rect x="{x:.2f}" y="{y:.2f}" width="{w:.2f}" height="{h:.2f}" rx="{r}" fill="{color}"/>'
def label(x,y,text,col=gray,align='start',size=12,bold=False):
    return f'<text x="{x:.2f}" y="{y:.2f}" fill="{col}" font-size="{size}" text-anchor="{align}" font-weight="{650 if bold else 450}">{esc(str(text))}</text>'
def circle(x,y,r,col):return f'<circle cx="{x:.2f}" cy="{y:.2f}" r="{r}" fill="{col}"/>'
def plot(series,xt,yt,xname,yname,caption,height=193,log=False,vert=(),dots=False):
    left,right,top,bot=59,628,40,height-30
    f=(lambda x:math.log10(x)) if log else (lambda x:x)
    X=lambda x:left+(right-left)*(f(x)-f(xt[0]))/(f(xt[-1])-f(xt[0]))
    Y=lambda y:bot-(bot-top)*(y-yt[0])/(yt[-1]-yt[0])
    s=label(4,17,yname,ink,'start',12,True)+label(right,height-1,xname,gray,'end',10.5)
    for v in yt:
        s+=line(left,Y(v),right,Y(v))+label(left-8,Y(v)+4,v,gray,'end',11)
    for i,x in enumerate(xt):
        s+=line(X(x),top,X(x),bot,grid,.6)+label(X(x),bot+15,x,gray,'middle',11)
    for x,text in vert:s+=line(X(x),top,X(x),bot,orange,1.2,'3 3')+label(X(x)+4,top+11,text,orange,'start',10.5,True)
    for i,(desc,color,points) in enumerate(series):
        xx=right-145*(len(series)-i)+15
        s+=line(xx,13,xx+16,13,color,3)+label(xx+21,17,desc,color,'start',11.6,True)
        pix=[(X(x),Y(y)) for x,y in points]
        d=' '.join(f'{x:.2f},{y:.2f}'for x,y in pix)
        s+=f'<polyline points="{d}" stroke="{color}" stroke-width="2.1" stroke-linejoin="round" fill="none"/>'
        if dots:s+=''.join(circle(x,y,2.4,color)for x,y in pix)
    return svg(height,s,caption)
def bars(data,maxval,cap,w1=138,w2=94):
    unit=(650-w1-w2)/maxval
    s=''
    for i,(text,val,desc,col) in enumerate(data):
        y=i*25+7
        s+=label(2,y+11,text,ink,'start',12,True)+rect(w1,y,unit*maxval,13,'#edf3f4')+rect(w1,y,val*unit,13,col)+label(649,y+11,desc,col,'end',11.5,True)
    return svg(len(data)*25+3,s,cap)
