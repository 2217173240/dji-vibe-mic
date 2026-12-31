from base import *
spec=lambda k,title:webref('specs-'+k,title)
sheet('04　 /　 FAMILY','六系列与连接路径','从实际连接识别硬件','优先确认 TX 发射器、RX 接收器、灯色、声道和固件，再看主机枚举。接收器的 USB 编号无法单独证明发射器型号、数量或声音来源。',f'''
{table('产品与发射器|标配或常见 RX|发射器无线规格摘要|本项目的证据边界',[
[spec('mic-mini','Mic Mini')+'<br>DMMT01','DMMR01','GFSK 2 Mb/s，BT 5.3，均 &lt;20 dBm','单发射器为主线基准。USB HID 和只读蓝牙串口分别验收。'],
[spec('mic-mini-2','Mic Mini 2')+'<br>DMMT02','DMMR01','GFSK 2 Mb/s，BT 5.3，均 &lt;20 dBm','标准 RX 沿用一代。手机版 4011 有短按报告，音频来源待核。'],
[spec('mic-mini-2s','Mic Mini 2S')+'<br>DMMT03','DMMR03','GFSK 1 / 2 Mb/s，BT 6.0，均 &lt;16 dBm','4015 样机有 HID 观察。避免连续双按导致模式改变。'],
[spec('mic','Mic')+'<br>AST01','ASR01','GFSK 1 / 2 Mb/s，&lt;20 dBm','保留为对照。不可从同品牌推出相同串口或按键协议。'],
[spec('mic-2','Mic 2')+'<br>DMT02','DMR02','GFSK 1 / 2 Mb/s，BT BR/EDR','型号少一个 M。手机版 RX 的蓝灯模式须单独验收。'],
[spec('mic-3','Mic 3')+'<br>DMT03','DMR03','SDR / Wi-Fi，BT 5.4，BLE &lt;10 dBm','已有蓝牙名与服务报告，仍缺有效状态和音频的实机证据。']
],[21,17,28,34])}
<p class="note">功率为厂商所列 EIRP 上限摘要。Mic 3 的 2.4 / 5 GHz 频段、地区及模式限制不同。完整列和条件见 {csvref('specs-zh')}。</p>
<h3>Mini 系列的三种接收器</h3>
{table('接收器|连接能力，具体以固件为准|标称距离与声道',[
['DMMR01','最多两枚 Mini，可跨代混连。','400 m · M / S / Ms'],
['DMMR02 绿灯','手机版，最多两枚 Mini。','300 m · M / S / Ms'],
['DMMR02 蓝灯','最多两枚。Mic 2 / 3 或一枚 Mini 搭一枚 Mic 2 / 3。','200 m · M / S / Ms'],
['DMMR03','最多四枚 Mini，四通道还需核实接收端与录音软件。','400 m · M 可加安全轨 / S / Q']
],[22,49,29],True)}
<p>上表距离适用开阔、无遮挡、无干扰的相应组合。{webref('guide-009954-zh','DJI 支持文档')}指出电脑上发射器蓝牙收音质量可能低于接收器连接。系统通话路径和应用自行读取的串口路径需要分别测量。</p>
{info('Mini 2S 实机有人观察到双击配对键切换模式，电源键相关操作还可能开始录制。按维护者建议，首轮只观察 HID，先练习一次，再考虑单按听写。禁止把双击键盘快捷键解释成双击发射器。',True)}
{refs(issue(5,8218351208,'手机版实机'),issue(5,8239586171,'2S 实机'),issue(5,8241803879,'维护者建议'),doc('dji-10.pdf','手机版手册',7),doc('dji-46.pdf','2S 手册',11),src('Docs/HardwareFamily.md','机型说明'),csvref('acoustic'))}
''')
def mechanical():
    s=label(3,15,'外廓投影　 /　 按相同比例画矩形，未画圆角与接口',ink,'start',12,True)
    for name,x,size,color in [('DMMT01',20,(26.55,26.06,15.96),green),('DMMT02 / 03',174,(28.58,28.04,13.52),blue),('DMMR01 / 03',338,(46.5,29.61,19.32),green),('DMMR02',505,(39.26,27.26,8.97),blue)]:
        w,h,d=size;k=2.7;cx=x+62
        s+=rect(cx-w*k/2,27+(29.61-h)*k,w*k,h*k,color,0)
        s+=label(cx,76,name,'white','middle',10.5,True)+label(cx,125,f'{w:g} × {h:g}',ink,'middle',12,True)+label(cx,141,f'厚 {d:g} mm',gray,'middle',11)
    return svg(146,s,'长度单位 mm。DJI 规格尺寸的示意投影，不能用于开模、放样或确定开孔。每个型号的重量与三维尺寸见完整规格表。')
sheet('05　 /　 DRAWINGS','图纸、结构和证据空白','公开图纸能回答什么','把官方配件尺寸图、手册部位图、监管样机照片和芯片参考电路分开。图纸索引给出型号、页码、证据用途、限制、来源及文件摘要。',f'''
{mechanical()}
<h3>磁吸配件的实际尺寸差异</h3>
{table('官方尺寸图，均为第 1 页|图上数值|能得出的结论',[
[doc('dji-32.pdf','Mini 2 磁铁')+' / '+doc('dji-53.pdf','2S 磁铁'),'Ø3.80 × 0.80 mm，R0.20，N52H，厚度方向充磁','两份 PDF 内容摘要相同。没有工作气隙、磁路和接触面参数，无法算出实装吸力。'],
[doc('dji-35.pdf','Mini 2 磁吸前盖'),'26.19 × 26.13 mm，PC','两枚磁铁，点胶装配，极性见原图。'],
[doc('dji-54.pdf','Mini 2S 磁吸前盖'),'26.22 × 26.13 mm，PA','长度相差 0.03 mm，材料不同，不能据此承诺互换。']],[29,32,39],True)}
<p>剖面中的 0.15 / 0.10 标注需结合 A-A、B-B 方向读取，不能当作所有尺寸的公差。前盖长度也不是发射器整机长度。对使用者更重要的是保持拾音孔和天线区域无遮挡，避免领夹接触衣物产生结构噪声。</p>
<h3>整机和内部结构对应到哪些页</h3>
<p>{doc('dji-17.pdf','一代 p5–8',5)}、{doc('dji-27.pdf','Mini 2 p5–8',5)}、{doc('dji-46.pdf','2S p5–7',5)} 标出灯、按键、接口和收纳位置。公开送测样机内部照片可按 {doc('7718363','DMMT01')}、{doc('7718404','DMMR01')}、{doc('8751366','DMMR02')} 查板件与软包电芯。2S 的内部照本次仅见条目，未据此声称核实元件丝印。</p>
{info('一代 TX、RX 的保密申请列出原理图、方框图、零件表、工作说明等长期保密材料。本次没有取得完整 PCB 走线、网表、固件按键去抖算法或电声标定数据。后文保留未知量，不从照片反推这些参数。',True)}
{refs(doc('7718314','DMMT01 保密申请'),doc('7718394','DMMR01 保密申请'),doc('8916004','DMMT03 申请'),doc('8915529','DMMR03 申请'),csvref('drawings','84 条图纸与页码'),csvref('pdf-index'))}
''')
sheet('06　 /　 COMPONENTS','器件与板级证据','芯片能力与成品行为分别核对','拆解只代表被拆的样机，表内器件沿用拆解作者的识别。厂商规格用于核对可能性，产品对外暴露的功能以成品资料和实际枚举为准。',f'''
{table('拆解来源|样机线索|工程解读',[
[webref('td-mini','Mic Mini'),'TX / RX 为 ATS3031L 系列。TX 有驻极体极头、天线弹片。RX 见 32 MHz、SKY66112 系列、TCA9535。','不要从晶振标称频率推导采样时钟公差。功放与天线增益分开看。'],
[webref('td-mini2','Mini 2'),'TX、标准 RX 报道为 ATS3031L 系列与 32 MHz 参考。TX 有 LDS 天线，射频前端标记不清。','相似平台不保证状态帧或配对键相同，保留独立适配验证。'],
[webref('td-mini2s','Mini 2S'),'ATS3231AL、24 MHz、SC89620S。TX 见 BIWIN BWCMAQD11G16G 和振动马达排线，RX 见 AW35615 系列。','可解释内录和接口差异。不能据此推出串口协商、USB 端点或一定开启双射频。'],
['充电盒','一代 HC32F176KATA，二代 HC32L196KCTA，均见 SC89601S。2S 见 GD32L233 系列、CH334H。','集线器与充电管理作用不同。充电、读盘、麦克风端点分别识别。'],
[webref('td-mic2','Mic 2')+' / '+webref('td-mic3','Mic 3'),'Mic 2 有 ATS2831DL、NAU85L40YGB 等。Mic 3 样机采用 BES2800HP。','DMT03 与 DMMT03 为不同产品、不同芯片线，勿合并适配规则。']
],[17,48,35],True)}
<h3>器件原厂资料中的上限</h3>
{table('项目|ATS3031(L) 系列|ATS3231CL / AL 系列',[
['核心 / DSP','M4F 96 MHz · TL420 170 MHz','STAR MC1 264 MHz · HiFi5+NN 504 MHz'],
['内存 / 串行闪存','632 KB / 16 Mbit','2.88 MB / 64 Mbit，外接存储另计'],
['接口与模式','USB 2.0 FS，单射频最高 2 Mb/s','USB 2.0 HS，双射频最高 4 Mb/s'],
['音频能力','ADC SNR 标称 &gt;104 dB','ADC SNR 标称 &gt;112 dB，INT8 100 GOPS']
],[25,32,43],True)}
<p>炬芯标出的 9 ms 是特定 2.5 ms LC3+ HR 条件，不能成为本项目的端到端延时指标。ATS3031(L) 在线表、历史报告与 DJI Mini 依次写有蓝牙 6.0、5.4、5.3。BES2800HP 网页与简表也存在 6.1 / 5.4 的不同表述，Mic 3 按 DJI 5.4 处理。</p>
{info('参考电路可用于定位模块职责，不能替代整机接线图。主机侧只启用已经观测且校验通过的输入能力，避免向未确定的通道发送探测命令。')}
{refs(webref('ats3031','炬芯对照表'),doc('part-3031-report.pdf','历史报告 p20',20),webref('part-3231-release','ATS3231'),webref('part-BES2800HP','BES'),doc('part-BES-brief1.pdf','BES 简表',2),doc('part-sky.pdf','SKY 前端'),doc('part-tca.pdf','TCA9535'),doc('part-SC89620-EVM.pdf','充电 EVM'),csvref('parts','76 条拆解线索'))}
''')
