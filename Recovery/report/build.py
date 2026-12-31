from base import *
import progress,hardware,radio,stream,limits,end
assert len(pages)==18
titles="""drawings 图纸与结构页码
pdf-index PDF 文件总索引
web-index 网页与标准入口
specs-zh DJI 六系列规格
firmware 固件发行记录
regional 区域登记记录
parts 拆解器件线索
acoustic 六系列声学对照
antenna Mini 天线效率与增益
antenna-mic3 Mic 3 天线效率与增益
conducted 传导峰值功率
bandwidth 带宽与边缘频率
sar SAR 送测条件
confirmation 确认高亮前后边界
recovery-wire 恢复与分片回放
recovery-grid 恢复窗口时序扫描
free-space 自由空间与菲涅耳区
indoor ITU 同层传播模型
energy 标称电量与功耗
capsule 灵敏度与理论电压
acoustic-path 双路径干涉
storage 录制空间与时长
sampling 按键采样相位
interop 编解码交叉验证
wire 帧分片与 PCM 逐点比较
delay 相关性与算法延迟
loss 丢帧序号与补偿
tones 单音增益与失真
speech 合成类语音增益对照
buffer 驱动队列压力试验
buffer-trace 短静音队列轨迹
startup-alt 启动预填对照实验
startup-bounds 启动下界与参数扫描
startup-prefix 相同前缀的两条输入
drift 时钟漂移
interpolation 线性插值幅频响应"""
names=dict(x.split(' ',1)for x in titles.splitlines())
assert set(D)==set(names),set(D)^set(names)
def flatten(key):
    data=D[key];headers=list(data[0])
    for row in data:
        assert list(row)==headers and all(type(s)==str for s in row.values())
        for v in row.values():
            assert not re.match(r'^\s*[=+@]',v),(key,v)
            assert not (v.startswith('-') and not v.startswith('- 产品和应用') and not re.fullmatch(r'-[\deE.+-]+',v)),(key,v)
    return {'headers':headers,'rows':[list(row.values())for row in data],'title':names[key]}
data=json.dumps({k:flatten(k)for k in names},ensure_ascii=False,separators=(',',':')).replace('<',r'\u003c')
def field(i,label,mini,maxi,start,step='any'):
    return f'<label for="{i}">{label}　<span class="note">{mini} – {maxi}</span></label><input type="number" step="{step}" min="{mini}" max="{maxi}" value="{start}" id="{i}" required>'
def tool(out,name,desc,*ins):
    return f'<section class="card"><h3>{name}</h3><p>{desc}</p>'+''.join(field(*q)for q in ins)+f'<output id="{out}" for="{" ".join(q[0]for q in ins)}" aria-live="polite"></output></section>'
contents=''.join(p.replace('@TOTAL',str(len(pages)))for title,p in pages)
options=''.join(f'<option value="p{i}">{i:02d}　{title}</option>' for i,(title,_) in enumerate(pages,1))
tools=f'''
<section id="calculate" class="tool screen">
<div class="between"><h2>改变条件，核对数量级</h2><button type="button" id="reset">恢复示例值</button></div>
<p>六个独立计算器，所有运算都在本地执行。结果只适用于各卡片的假设。没有设备读写或真实快捷键。</p><div class="columns">
{tool('decision','按键是否先于高亮','固定示例 #24。发送窗口 [6550, 7400) ms，补偿 5 ms。假定校验后无额外排队，其他时钟均有效。',('button','按键字节到达 / ms',5000,8000,6549,1),('valid','完整报告校验 / ms',5000,8000,6600,1))}
{tool('rf','自由空间传播','无遮挡，按真空光速。没有接收机灵敏度、反射或额外损耗信息。频率输入仅供计算。',('distance','传播距离 / m',1,5000,400),('mhz','频率 / MHz',2000,6000,2440))}
{tool('samples','瞬时采样模型','每 110 ms 观察一次，连续按住，初相均匀，不考虑固件锁存和消抖。',('hold','按住 / ms',0,2000,55,1))}
{tool('gain','单点幅度映射','输入为归一化峰值的绝对值。这里计算单个点的增益，与正弦基波增益不同。',('amp','输入幅度',0,1,.5))}
{tool('clock','时钟偏差','标称 48 kHz，正值为生产端更快。未校正漂移按恒定速差积分，限速值按 ±2000 ppm。',('ppm','相对速差 / ppm',-10000,10000,100),('seconds','持续秒数',1,86400,60))}
{tool('comb','等幅同源双路径','声速 343 m/s，无额外相移。零点可能位于可听频段之外。真实空间未必发生完全抵消。',('dx','两条路径的长度差 / cm',0.1,500,10))}
</div></section>
{(root/'field.html').read_text()}
<section id="explore" class="tool screen">
<h2>资料检索与原文定位</h2>
<p>按型号、报告编号、字段或关键词检索当前表，多个词用空格分隔。横向滚动可查看原文链接、页码或摘要。切换表格时重置关键词。</p>
<div class="filter"><label>数据表<select id="catalog"></select></label>
<label>查找<input type="search" id="search" placeholder="例如 DMMT03、磁铁、7718313"></label>
<button type="button" id="clear">清空筛选</button></div>
<div class="pager"><span id="count" aria-live="polite"></span><code id="dbfile"></code><button id="prev">上一页</button><button id="next">下一页</button><button id="export">导出筛选 CSV</button></div>
<div id="rows" tabindex="0" role="region" aria-label="检索结果"></div>
<p class="note">空白值显示为 —。只有手动点击来源才会打开外部链接。PDF 页码指文件中的页序。检索表保留原始数值，网页展示的计算值可能四舍五入。CSV 中长编号及摘要宜作为文本导入。</p></section>
<div class="end screen"><a href="#p1">返回报告首页 ↑</a>　　　DJI Vibe Mic　 ·　2026.12.31</div>
'''
html=f'''<!DOCTYPE html><html lang="zh-CN"><head><meta charset="UTF-8"><meta name="referrer" content="no-referrer"><meta name="viewport" content="width=device-width, initial-scale=1">
<meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; base-uri 'none'; form-action 'none'; object-src 'none'">
<title>DJI Vibe Mic　·　硬件、时序和软件独立核验</title>
<style>{(root/'main.css').read_text()}
@media screen{{.paper,.refs .paper{{display:none}}}}
</style></head><body>
<nav class="screen"><div class="wrap"><b>DJI VIBE MIC　 /　 独立核验</b><select aria-label="跳转到报告章节" id="jump"><option value="p1">章节  01–18</option>{options}</select><a href="#calculate">计算器</a><a href="#field">实机记录</a><a href="#explore">查数据与图纸</a><button id="print">打印报告</button></div></nav>
<main>{contents}</main>
{tools}<script type="application/json" id="source">{data}</script>
<script>{(root/'app.js').read_text()}

{(root/'field.js').read_text()}</script></body></html>'''
(E/'index.html').write_text(html)
print('tables',len(names),'rows',sum(map(len,D.values())),'pages',len(pages),'html',len(html))
