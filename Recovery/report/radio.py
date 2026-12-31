from base import *
def radio_rows():
    grouped=defaultdict(list)
    for x in D['antenna']:
        if x['in_nominal_band']=='1':grouped[x['model'],x['path']].append(x)
    rows=[]
    for (model,path),items in grouped.items():
        x=items[0]
        def band(data,key,d=2):
            t=[float(r[key])for r in data]
            return f'{min(t):.{d}f}–{max(t):.{d}f}'
        power=[r for r in D['conducted']if r['model']==model and r['radio'].startswith('2.4G') and r['path']==path]
        if len(power)==0:
            power=[r for r in D['conducted']if r['model']==model and r['radio'].startswith('2.4G')]
        bw=[r for r in D['bandwidth']if r['model']==model and r['radio'].startswith('2.4G') and '99'in r['metric'] and (not r['path'] or r['path']==path)]
        rows.append([a(x['url'],model+(' '+path if path!='single' else '')), x['antenna'].split('，')[0],
                      band(items,'eff_percent',2 if model=='DMMR02'else 0),x['declared_gain_dBi'],
                      a(power[0]['url'],band(power,'conducted_peak_dBm')),a(bw[0]['url'],band(bw,'bandwidth_MHz',3)) if bw else '未列'])
    return table('天线资料|形式|效率 %|dBi|峰值 dBm|99% BW MHz',rows,[22,11,16,9,20,22],True)
def effchart():
    def series(m):return [(int(x['frequency_MHz']),float(x['eff_percent']))for x in D['antenna']if x['model']==m and x['in_nominal_band']=='1']
    return plot([('一代 TX',orange,series('DMMT01')),('一代 RX',green,series('DMMR01')),('手机版 RX',blue,series('DMMR02'))],list(range(2400,2481,10)),[30,40,50,60],'频率 / MHz','天线效率 / %','原表带内离散数据。连线仅帮助阅读。报告采用 50 Ω、线极化，装在人体、电脑或手机附近时性能可能改变。',162,dots=True)
sheet('07　 /　 RF EVIDENCE','天线与射频报告','天线效率、端口功率、带宽分别看','下表传导峰值功率及带宽仅列 2.4 GHz 私有模式。蓝牙各模式单列在数据表。',f'''
{radio_rows()}
<p class="note">点击型号或数值打开报告页。dBi 为天线资料标称增益。DMMR03 带宽表仅列 ANT0，双天线功率不能相加。</p>
{effchart()}
<h3>不能直接代入链路预算的数值</h3>
<p>天线总效率换算为 10 log₁₀(η)，一代 TX 在 2440 MHz 的 41% 约为 −3.87 dB。原表列 −3.86 dB，同时该频点增益为 −0.28 dB。方向增益已经包含效率贡献，不能再扣一次效率损耗。</p>
<p>一代、手机版和 2S 这组传导测试报告列出的不确定度分别为 ±0.99、±0.75、±0.40 dB。不能把不同频率或模式的峰值、天线最大值与零售 EIRP 上限随意拼接，也不能据此独立作合规结论。</p>
{info('<strong>两处证据空白</strong>　Mini 2 的 DMMT02 可查 DJI 符合性声明和多个地区记录，未取得对应 FCC 天线展品。另一个产品 Mic 3 的 DMR03 ANT1 在 2.4 GHz 的逐点效率只有 16.57–21.91%，缺 2430 MHz，和概述的 ≥30% 不一致。保留原值与缺项。',True)}
<p class="note">DMMT02 另见日本 018-250201、韩国 R-C-osm-DMMT02、巴西 06711-25-12261、NCC CCAH25LPC410T3 。</p>
{refs(doc('doc-2691.pdf','DMMT02 · DJI 声明'),doc('8299508','Mic 3 RX 天线 p3',3),csvref('antenna'),csvref('antenna-mic3'),csvref('conducted'),csvref('bandwidth'),csvref('sar'),csvref('regional'))}
''')
def lossplot():
    def s(f):return [(float(r['distance_m']),float(r['FSPL_dB']))for r in D['free-space']if int(r['f_MHz'])==f]
    return plot([('2.44 GHz',green,s(2440)),('5.80 GHz 对照',orange,s(5800))],[1,2,5,10,20,50,100,200,400],[40,55,70,85,100,115],'距离 / m，对数轴','自由空间损耗 / dB','同距离下 5.80 GHz 的理想损耗高约 7.52 dB。该频段仅作跨产品对照，Mini 系列本表采用 2.44 GHz。',185,True)
def spaces():
    out=[]
    for r in D['free-space']:
        if r['f_MHz']!='2440' or int(r['distance_m'])not in [1,10,50,200,400]:continue
        out.append([r['distance_m'],*(f'{float(r[k]):.3f}'for k in ('FSPL_dB','prop_us','first_Fresnel_mid_m','sixty_pct_mid_m','ideal_RX_if_16dBm_EIRP_0dBi'))])
    return table('距离 m|损耗 dB|传播 µs|中点 R₁ m|0.6 R₁ m|示例接收 dBm',out,[13,16,16,18,16,21],True)
sheet('08　 /　 PROPAGATION','传播模型与软件边界','400 米的传播时间只有 1.33 微秒','按键和音频的数十毫秒延时不能归因于电波飞行时间。真正应测的是成帧、无线重传、设备缓存、主机排队和渲染时序。',f'''
{formula('λ = c/f         L = 20 log₁₀(4πd/λ)         t = d/c\n第一菲涅耳区中点半径 R₁ = √(λd/4)           c = 299 792 458 m/s')}
{lossplot()}
{spaces()}
<p class="note">2.44 GHz，λ ≈ 0.1229 m。最后一列是假设 16 dBm EIRP、0 dBi 接收增益、无额外损失的理想上界示例。0.6 倍半径仅作几何参考，地面反射、绕射和人体遮挡不在自由空间模型里。</p>
<h3>室内相同距离也会不同</h3>
<p>按 ITU-R P.1238-13 同层办公环境给出的拟合，在 10 m、2.44 GHz 下，视距中位损耗 56.93 dB，σ 为 3.68 dB。非视距中位损耗 63.33 dB，σ 为 5.01 dB。模型差 6.40 dB，不能当作一堵墙或人体的固定衰减。</p>
{formula('接收余量 = EIRP + 接收方向增益 − 路径损耗 − 其他损耗 − 最低可用接收功率')}
{info('接收灵敏度、现场噪声、干扰占空比及重传调度未知。软件应响应实际序号中断、CRC、帧龄和空闲报告。不能由距离推算丢包率，也不要按信号强弱自动放宽发送确认。')}
{refs(doc('itu-p525-5','ITU-R P.525-5 p4',4),doc('itu-p526-16.pdf','P.526-16 p5',5),doc('itu-p1238-13.pdf','P.1238-13 p8',8),csvref('free-space'),csvref('indoor'))}
''')
def powerrows():
    rows=[]
    for x in D['energy']:
        if x['kit']not in ['mic-mini','mic-mini-2','mic-mini-2s'] or x['model'].startswith('DMMCS')or (x['model']=='DMMR01' and x['kit']=='mic-mini-2'):continue
        watts=x['equivalent_mW']
        rows.append([a(x['url'],x['model']),x['mAh']+' / '+x['V'], x['published_Wh'],f'{float(x["calc_Wh"]):.4f}', x['nominal_h']or'—',f'{float(watts):.2f}'if watts else '—'])
    return table('型号|mAh / V|公布 Wh|乘积 Wh|标称 h|等效 mW',rows,[18,21,16,16,13,16],True)
sheet('09　 /　 POWER','电芯、温度与固件','不把送测电芯当成零售批次','用 mAh × V ÷ 1000 核对标称能量，再用公布 Wh ÷ 续航估计等效平均功率。结果适用于对应标称工况，无法代替电流波形、瞬时峰值或寿命预测。',f'''
{powerrows()}
<p class="note">一代续航为一发一收，二代和 2S 为两发一收。近距无干扰，接相机，降噪关闭，2S TX 内录也关闭。DMMR01 在两套中列值相同。Mini 2 TX 计算为 0.44118 Wh，公布为 0.45 Wh，数据表同时保留两个值。</p>
<h3>Mini 2S 电池资料有两组数值</h3>
{table('来源|发射器 DMMT03|接收器 DMMR03',[
[webref('specs-mic-mini-2s','DJI 零售规格'),'124 mAh · 3.91 V · 0.484 Wh','185 mAh · 3.91 V · 0.723 Wh'],
[webref('td-mini2s','拆解样机记录'),'BSX203-124-3.91','BSX203-185-3.91'],
['送测报告 §4.1',doc('8915895','BSX300-114-3.87',6)+' · 0.442 Wh',doc('8915548','BSX300-170-3.87',6)+' · 170 mAh']],[24,38,38],True)}
<p>多个射频报告重复列出第二组型号，公开文件没有解释原因。应先核对手中产品、地区、硬件版本和固件。若要提供低电量提醒，优先使用设备报告，避免用标称续航倒推百分比。</p>
<h3>固件与充电条件也会改变复测结果</h3>
<p>{doc('dji-14.pdf','一代')}、Mini 2、手机版接收器的公开记录有 2026-04-21 的 V02.03.17.00。2S 的 2026-12-28 V30.01.07.01 只笼统说明修复已知问题，不能推断特定双击或串口行为已改变。记录各组件的实际版本，未读到则填未知。</p>
{info('Mini 收发器规格列工作 −10 至 45 °C、充电 5 至 45 °C。充电盒充电为 5 至 40 °C。盒子的工作温度因型号而异。断连、供电切换或盒内收纳都应取消待定操作，重新就绪后再接受新按下。')}
{refs(doc('8915960','TX SDR · p6',6),doc('8915967','TX LE · p6',6),doc('8915549','RX SDR · p6',6),a(next(x['url']for x in D['firmware']if x['product']=='Mic Mini 2S'),'2S 发行说明'),csvref('firmware'),csvref('energy'))}
''')
sheet('10　 /　 ACOUSTICS','声学、声道与存储','声压不能直接换算成软件增益','以 1 kHz、94 dB SPL 为参考。声压约 1 Pa RMS，灵敏度可推算模拟电压范围。前置增益、模数转换满量程、降噪和设备限幅仍决定最终 PCM 电平。',f'''
{formula('p = 20 μPa × 10^(SPL/20)　　·　　U = 1 V × 10^((灵敏度 dBV + SPL − 94)/20)')}
{table('发射器|灵敏度 dBV|94 dB SPL 对应 mV RMS|等效噪声|最大声压级',[
['Mini / Mini 2','−40 ± 3','7.08 – 10.00 – 14.13','24 dBA','120 dB SPL'],
['Mini 2S / Mic 3','−36 ± 1','14.13 – 15.85 – 17.78','22 dBA','126 @1% / 130 @10% THD'],
['Mic 2','−35.5 ± 2.5','12.59 – 16.79 – 22.39','21 dBA','120 dB SPL']],[22,16,26,13,23],True)}
<p class="note">电压依次为灵敏度下界、标称、上界。Mini 2 的{webref('snapshot-specs-cn-mic-mini-2','中文')}与{webref('snapshot-specs-uk-mic-mini-2','英文')}规格快照列 1% THD，法语移动页及一代未标。SPL、dBA、dBV 和 dBFS 的参考量不同。初代 Mic 的比较表未列出相同的灵敏度，留空。</p>
<h3>混合两个通道有什么代价</h3>
<p>完全同相、同源的 −6 dB 安全轨约为主轨的 0.501 倍。若把两者直接求平均，结果比主轨低 2.49 dB，且安全轨无法再单独救回过载。若两个通道来自不同位置的麦克风，等幅同源声的路径差 Δ 会产生梳状滤波。</p>
{table('路径差|按 343 m/s 估计的时差|48 kHz 对应采样|首次完全抵消频率',[[f'{float(r["path_difference_m"])*100:g} cm',f'{float(r["delay_ms"]):.3f} ms',f'{float(r["samples_48k"]):.2f}',f'{float(r["first_null_Hz"]):.0f} Hz']for r in D['acoustic-path']if r['path_difference_m']in ['0.05','0.1','0.2','0.343']],[18,32,23,27],True)}
<p class="note">理想同幅延迟叠加的第一个零点为 c / (2Δ)。房间反射、声源差异与实际通道矩阵会改变零点深度。仅知道是双通道，无法决定应该相加、选左轨或选右轨。</p>
<h3>内录与主机音频是两条不同路径</h3>
<p>2S 的约 14.5 GB 按十进制、单声道、48 kHz 连续 PCM 估算，24 位每秒 144,000 B，约 27.97 小时。32 位每秒 192,000 B，约 20.98 小时。官方约 28 / 22 小时还受可用空间、单位与封装影响。两轨时数据率翻倍。</p>
{info('产品默认优先单 TX 和 M 模式。迁移到多通道设备时，分别验证哪个通道有声、是否是安全轨、是否与按键来自同一设备。无法唯一判定时隐藏发送能力并提示选择，不自动换用系统麦克风。')}
{refs(webref('compare-uk','DJI 全系对照'),webref('faq-mic-mini-2s','2S FAQ'),doc('dji-46.pdf','2S 声道',11),csvref('capsule'),csvref('acoustic-path'),csvref('storage'))}
''')
