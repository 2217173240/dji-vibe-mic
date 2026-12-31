"use strict";
const byId = id=>document.getElementById(id);
const tables=JSON.parse(byId("source").textContent);
const catalog = byId('catalog'), search=byId('search'),box=byId('rows'),pageSize=24;
let offset=0,selected=[],table,key;
const make=(name,txt)=>{const n=document.createElement(name);n.textContent=txt;return n};
for(const [name,t] of Object.entries(tables)){
  const item=make('option',t.title+'  ·  '+t.rows.length);
  item.value=name;catalog.add(item);
}
function display() {
  box.replaceChildren();box.scrollLeft=0;box.scrollTop=0;
  const el=document.createElement('table');
  let head=el.createTHead().insertRow();
  for (const name of table.headers) {let c=make('th',name);c.scope='col';head.append(c)}
  let body=el.createTBody();
  for(const row of selected.slice(offset,offset+pageSize)){
    let tr=body.insertRow();
    row.forEach((value,i)=>{
      let td=tr.insertCell();
      if(/^https?:\/\//i.test(value)) {
        const a=make('a',table.headers[i]==='retrieved'?'取得地址':'打开原文 ↗');
        a.href=value;a.referrerPolicy='no-referrer';a.target='_blank';a.rel='noopener noreferrer';a.title=value;td.append(a);
      }else{
        td.textContent=value||'—';
        if(table.headers[i]==='sha256')td.className='sha';
        else if(value.length>19)td.className='wide';
      }
    });
  }
  if (!selected.length) box.append(make('p','没有匹配项。可减少关键词，或切换到其他数据表。'));
  else box.append(el);
  byId('count').textContent='匹配 '+selected.length+' 条'+(selected.length?'　/　当前 '+(offset+1)+'–'+Math.min(offset+pageSize, selected.length):'');
  byId('prev').disabled=offset===0;
  byId('next').disabled=offset+pageSize>=selected.length;
}
function loadTable(){
  key=catalog.value;
  table=tables[key];
  const terms=search.value.toLowerCase().trim().split(/\s+/).filter(Boolean);
  selected=!terms.length?table.rows:table.rows.filter(row=>{
    const haystack=row.join(' ').toLowerCase();
    return terms.every(term=>haystack.includes(term));
  });
  byId('dbfile').textContent=(key==='pdf-index'?'':'data/')+key+'.csv';
  offset=0;display();
}
byId('next').onclick=()=>{offset+=pageSize;display()};
byId('prev').onclick=()=>{offset=Math.max(offset-pageSize,0);display()};
byId('clear').onclick=()=>{search.value='';loadTable();search.focus()};
byId('export').onclick=()=>{
  const quote=v=>'"'+v.replace(/"/g,'""')+'"';
  const txt=[table.headers,...selected].map(r=>r.map(quote).join(',')).join('\r\n');
  const url=URL.createObjectURL(new Blob(['\ufeff',txt,'\r\n'],{type:'text/csv;charset=utf-8'}));
  const a=document.createElement('a'); a.href=url;a.download=key+'-selection.csv';a.click();setTimeout(()=>URL.revokeObjectURL(url),1000);
};
catalog.onchange=()=>{search.value='';loadTable()};
search.oninput=loadTable;
document.querySelectorAll('[data-file]').forEach(a=>a.addEventListener('click',()=>{
  catalog.value=a.dataset.file;search.value='';loadTable();
}));
byId('jump').onchange=e=>{location.hash=e.target.value;e.target.selectedIndex=0};
byId('print').onclick=()=>window.print();
function calculate(){
  function num(id){
    const inp=byId(id);return inp.validity.valid&&inp.value!==''?Number(inp.value):NaN;
  }
  const d=num('distance'),fm=num('mhz'),w=299792458/(fm*1e6),db=x=>20*Math.log10(x);
  const fmt=(x,n=2)=>x.toFixed(n);
  const msg='请输入标注范围内的数值。';
  byId('rf').textContent=Number.isFinite(d+fm)?'理想损耗 '+fmt(db(4*Math.PI*d/w))+' dB　·　传播 '+fmt(1e6*d/299792458,3)+' µs　·　中点 R₁ '+fmt(Math.sqrt(w*d/4),3)+' m':msg;
  const h=num('hold'),a=Math.max(0,1-h/110),b=Math.min(1,Math.max(0,h/110-1));
  byId('samples').textContent=Number.isFinite(h)?'没有高电平 '+fmt(100*a,1)+'%　·　恰好一次 '+fmt(100*(1-a-b),1)+'%　·　多次 '+fmt(100*b,1)+'%':msg;
  const ppm=num('ppm'),sec=num('seconds');
  byId('clock').textContent=Number.isFinite(ppm+sec)?'未校正偏差 '+fmt(ppm*sec/1000,3)+' ms，等于 '+fmt(ppm*sec*0.048,2)+' 个采样。限速后仍至少相差 '+fmt(Math.max(0,Math.abs(ppm)-2000)*.048,2)+' 个采样/秒。':msg;
  const x=num('amp'),y=x<=.375?2*x:1-1/(32*x-8);
  byId('gain').textContent=Number.isFinite(x)?'输出幅度 '+fmt(y,5)+'　·　'+(x===0?'静音，无比值':('瞬时幅度增益 '+fmt(db(y/x))+' dB'))+'　·　'+(x<=.375?'线性区':'限幅区'):msg;
  const p=num('button'),v=num('valid');
  let verdict=msg;
  if(Number.isFinite(p+v)){
    if(v<p) verdict='时间顺序无效，按键字节不能比完整校验更晚。';
    else if(v-p>=170)verdict='按键已达 170 ms 新鲜度边界，取消。';
    else if(v-5<6550||v-5>=7400)verdict='校准后的主机时间不在发送窗口内。';
    else if(p<6550)verdict='即使校准时钟均通过，#24 也会拦截。按键早到 '+fmt(6550-p,0)+' ms。';
    else verdict='通过此处下界检查，仍须其他时钟、会话与焦点全部有效。';
  }
  byId('decision').textContent=verdict;
  const dx=num('dx');
  byId('comb').textContent=Number.isFinite(dx)?'到达时差 '+fmt(dx*10/343,3)+' ms　·　首个零点 '+fmt(343*50/dx,1)+' Hz　·　间隔 '+fmt(343*100/dx,1)+' Hz':msg;
}
document.querySelectorAll('#calculate input').forEach(el=>el.oninput=calculate);
byId('reset').onclick=()=>{document.querySelectorAll('#calculate input').forEach(el=>{el.value=el.defaultValue});calculate()};
catalog.value='drawings';loadTable();calculate();
