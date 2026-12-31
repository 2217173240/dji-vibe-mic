from base import *
def packetchart():
    s=label(2,17,'每帧 125 B　 /　 偏移从 0 开始',ink,'start',12,True)
    for j,(w,title,colour)in enumerate([(110,'0–10　帧信息',gray),(97,'11　状态',orange),(92,'12　序号',blue),(255,'13–123　压缩音频 111 B',green),(67,'124',gray)]):
        x=5+[0,115,217,314,574][j];s+=rect(x,27,w,28,colour)+label(x+w*.5,46,title,'white','middle',11.8,True)
    s+=label(4,82,'22 帧组一份状态　 /　 一帧取一个字节',ink,'start',12,True)
    for i in range(22):
        x=6+29*i
        col=orange if i==12 else (blue if i==9 else '#e4eeef')
        s+=rect(x,91,26,23,col,2)+label(x+13,107,i,'white'if i in (9,12)else ink,'middle',11,True)
    s+=label(280,132,'CRC',blue,'middle',11,True)+label(367,132,'按键',orange,'middle',11,True)
    s+=line(385,126,640,126,green,1.7)+label(511,142,'余下 9 帧，名义 45 ms',green,'middle',11,True)
    return svg(148,s,'依据项目对一代 Mini 的观测。色块示意字段，宽度未按字节比例绘制。帧内偏移 12 和状态内偏移 12 含义完全不同。')
sheet('11　 /　 TRANSPORT','蓝牙帧与采样边界','三个时间点承担不同责任','读到音频载荷、读到按键、收齐状态并验证，这三件事可能发生在不同回调。主机记录到的是数据到达时间，固件内部的物理时刻仍然未知。',f'''
{packetchart()}
{stats(('240','采样 / 帧，48 kHz × 5 ms'),('177.6 kb/s','111 B × 8 ÷ 5 ms'),('110 ms','22 帧 × 5 ms 的名义周期'))}
<p>一代 Mini 采用项目观测到的串口服务 0x1101、RFCOMM 通道 12。每帧取偏移 11 组成状态，序号在偏移 12。状态自身的偏移 12 为按键，偏移 9 是 CRC。只有完整包与状态均通过校验后才赋予按键语义。五帧测试包额外含 7 B，在此封装下为 202.24 kb/s，未包含无线和蓝牙栈开销。</p>
<h3>110 ms 周期能否解释短按漏报</h3>
<p>假设固件只做瞬时采样、没有锁存、相位在 0–109 ms 均匀分布。按住 h 毫秒且 0 ≤ h ≤ 110 时，完全采不到的比例为 1 − h/110。若 110 &lt; h &lt; 220，看到至少两次高电平的比例为 h/110 − 1。</p>
{table('假设按住时长|没有高电平|恰好一次|多次高电平',[[r['hold_ms']+' ms',*(f'{float(r[k]):.1%}'for k in ('p0','p1','p_multiple'))]for r in D['sampling']if r['hold_ms']in ['20','55','110','165','220']],[28,24,24,24],True)}
{info('固件可能消抖、锁存或规范化脉冲。这个模型不能转成用户必须按住 110 ms 的要求，更不能拿来过滤 1 ms 的 USB HID 释放。统一的是一次意图最多触发一次。',True)}
{refs(src('Docs/MicMiniConstraints.json','机器可读约束'),src('Sources/RemoteCore/Radio.swift','Radio'),src('Sources/MenuApp/StreamWorker.swift','StreamWorker'),src('Docs/WireEvidence.md','实测边界'),webref('apple-rfcomm','IOBluetooth'),csvref('sampling'))}
''')
def codecs():
    output=[]
    for mode in ('normal','HR'):
        for enc in ('ETSI-float','ETSI-fixed'):
            t=[r for r in D['interop']if r['mode']==mode and r['encoder']==enc and r['decoder']=='VMDecode']
            assert len(t)==12
            errors=[float(r['error_ref_db'])for r in t if r['signal']!='silence']
            bad=sum(int(r['status_nonzero'])for r in t)
            total=sum(int(r['frames'])for r in t)
            output.append([('常规' if mode=='normal'else 'HR')+' / '+('浮点'if enc=='ETSI-float'else '定点'),f'{total:,}',f'{total-bad:,}',f'{bad:,}',f'{statistics.median(errors):.2f}',f'{max(errors):.2f}'])
    return table('ETSI 编码|帧|返回 0|返回非 0|中位误差 dB|最大误差 dB',output,[21,11,14,17,19,18],True)
sheet('12　 /　 CODEC','编解码交叉验证','返回成功也可能解错模式','用两套 ETSI 参考编码器独立生成比特流，再经项目实际 VMDecode 解码。对照同一输入、同一模式的 ETSI 浮点解码输出。',f'''
<h3>固定相同帧长与码率，主动错配高分辨率模式</h3>
<p>ETSI TS 103 634 V1.7.1 配套参考实现，EP 关闭。48 kHz 单声道，每帧 5 ms、111 B。12 类合成信号各 2 秒，含静音、扫频、窄带正弦、脉冲、噪声与合成类语音。288 组对照另含项目所用 liblc3 的编解码路径。</p>
{codecs()}
<p class="note">误差为 20 log₁₀(误差 RMS / 参考信号 RMS)，越低越接近参考。每行 11 个非静音片段，统计的帧返回码包括静音。接近 0 dB 意味着误差量级接近参考本身。这里只验证互操作性，不构成标准符合性认证。</p>
{info('<strong>反例</strong>　HR 浮点编码的 8 kHz 正弦，400 帧中有 399 帧返回 0，但实际输出与正确参考的相关系数仅 0.094。不能根据帧长或连续若干次解码成功切换模式。',True)}
<h3>让参考编码穿过实际解析器与批处理逻辑</h3>
<p>每次包装为 1、3、5 或 8 帧一包，每种测试使用 6 种回调切分方式，从逐字节到整个缓冲区。逐个验证音频帧时间戳、序号、状态、按键时间戳和发出的 PCM 值。普通模式 576 条路径共 4,988,808 次回调、230,400 帧，包含同一编码内容的重复回放。</p>
{stats(('55,290,240','已输出并逐采样比对一致'),('5,760','仍在缓冲尾部，单列不计入通过数'),('10,368','完整状态，含 1,152 次按下状态'))}
<p>比对基准是同一解码器连续处理时的输出。HR 错配回放另有 164,208 次隐藏处理，即使分片与连续输出一致也不能证明解码正确。伪随机信号相关峰在 120 个采样，约 2.5 ms，加一帧 5 ms 后与 7.5 ms 算法延迟吻合，未包含设备、无线、主机和听写链路。</p>
{refs(doc('etsi-1.7.1.pdf','ETSI 模式与码率 p23',23),doc('etsi-1.7.1.pdf','算法延迟 p26',26),webref('etsi-reference.zip','ETSI 配套源码'),src('Vendor/liblc3/UPSTREAM.txt','项目依赖版本'),csvref('interop'),csvref('wire'),csvref('delay'))}
''')
def limiterchart():
    x=[i/200 for i in range(201)]
    y=lambda v:2*v if v<=.375 else 1-1/(32*v-8)
    return plot([('原始幅度',blue,[(v,v)for v in x]),('应用输出',green,[(v,y(v))for v in x])],[0,.125,.25,.375,.5,.625,.75,.875,1],[0,.25,.5,.75,1],'输入绝对值','输出绝对值','按实际映射式计算。非线性起点 0.375 对应输入约 −8.52 dBFS 峰值，输出 0.75。负半轴按符号对称。',186,False,[(.375,'限幅起点')])
def tones():
    rows=[]
    for r in D['tones']:
        if r['frequency_hz']=='1000' and r['amplitude'] in ['0.08','0.375','0.5','0.95']:
            rows.append([r['amplitude'],*(f'{float(r[k]):.3f}'for k in ('app_peak','app_gain_db','raw_residual_dbc','app_residual_dbc'))])
    return table('输入峰值|输出峰值|基波增益 dB|解码残差 dBc|处理后残差 dBc',rows,[16,17,21,22,24],True)
sheet('13　 /　 LEVELS','增益与失真','低电平提升和大声失真可以同时存在','对项目的实际音频映射做了 360 组单音测试。把解码本身与后续增益分开，避免把限幅产生的谐波误判成无线链路损坏。',f'''
{formula('a = |x|     a ≤ 0.375 时，|y| = 2a     其余情况，|y| = 1 − 1/(32a − 8)')}
{limiterchart()}
<h3>1 kHz 合成正弦在不同电平下的结果</h3>
{tones()}
<p class="note">残差为扣除基波后相对基波的 RMS，包含其他频率分量和数值误差。它区别于硬件 THD+N 测量。17,280,000 个采样的映射对照中，最大绝对误差小于 3.73 × 10⁻⁸。</p>
<h3>尝试用逐帧增益替代现有曲线</h3>
<p>另造 99 段合成类语音，共 9,504,000 个采样。45 段有采样进入非线性区。候选算法把 5 ms 块峰值压在 0.95 内，用 80 ms 指数释放回到两倍增益。它能降低单音谐波，却会在相邻块改变增益。</p>
<p>按对输入作最佳线性拟合后的残差比较，只有 9 段更低。峰值为 0.98 的子集里，原映射中位残差 −17.46 dB，替代方案 −15.28 dB。测试未包含真人、自动语音识别准确率、设备降噪或主观听感。</p>
{info('保留当前默认曲线。实机上先用正常说话与较大音量分别测量上游削波、进入限幅的比例与听写结果。已经在模拟前端或发射器中削掉的峰值，主机端降增益无法恢复。')}
{refs(src('Sources/RemoteCore/Audio.swift','VoiceDecoder'),src('Sources/MicAudio/MicAudio.c','VMDecode'),csvref('tones'),csvref('speech'),csvref('loss'))}
''')
def jitterchart():
    cases=[r for r in D['buffer']if r['duration_s']=='18']
    counts=Counter(int(r['delay_cap_ms'])for r in cases if int(r['silent_samples'])>0)
    s=''
    for i,d in enumerate([0,4,8,10,12,16,24,40,60]):
        x=29+i*68;v=counts[d];y=112-v*.46
        s+=rect(x,y,46,max(1,v*.46),green if d<12 else orange,2)+label(x+23,y-5,v,ink,'middle',11.5,True)+label(x+23,130,f'{d} ms',gray,'middle',11)
    return svg(136,s,'每个延迟上限有 270 个确定性场景。柱值为开始输出后出现静音的场景数。每组包括不同回调大小、三种排队形式和极端组合。')
sheet('14　 /　 QUEUE','丢帧与缓冲','什么时候会出现短静音','用 Driver/Buffer.h 的真实 C 队列，以固定非零样本输入。把启动等待与首个非零样本后的静音分开统计。以下为参数扫描，不能解释为真实用户发生率。',f'''
{jitterchart()}
<h3>一个能精确定位到采样的反例</h3>
<p>480 个采样一轮，混合输入块，排队延迟上限 8 ms。渲染到 170 ms 时队列只剩 243 个采样，插值需要相邻两点，交付 242 个，剩下 238 个位置填零。下一批在 172.75 ms 才到，已经错过本轮。重新预填后，连续静音共 1,198 个采样，约 24.96 ms。</p>
{table('真实 C 队列 · 共 3,159 个组合|结果',[
['40 秒，延迟上限 4 ms，速差 ±2000 ppm 范围','560 组固定输入块通过。70 组混合块中 3 组在 −2000 ppm 下有缺口。'],
['18 秒，9 种延迟上限，零速差','2,430 组里 519 组出现静音，4 组有跳过采样迹象。'],
['120 秒，固定 1,200 个采样，±4000 ppm 扫描','99 组中 42 组有缺口或跳样。环路限速为 ±2000 ppm。']
],[44,56],True)}
<p>48 kHz 下，100 ppm 每分钟相差 6 ms。驱动以 0.5 s 时间常数平滑误差，5 s 尺度调整读速，峰值 96 个采样/秒。预填 40 ms、调度余量 10 ms、积压基准 120 ms。线性插值在半采样相位的幅频响应为 |cos(πf/48000)|，8 kHz 约 −1.25 dB，实际相位随时间变化。</p>
<h3>为什么暂不增加全局等待</h3>
<p>在临时副本中给不整齐的首批数据多留余量。12,000 个一秒启动场景中，有静音的组合从 3,443 降到 3,031，但 2,639 组启动更慢，最多约 20.08 ms。该实验只覆盖人工输入分布，仍需实机比较首字延迟与缺口，不能直接改默认值。</p>
{info('序号回放另测 96 组。丢 1–4 帧可补偿，丢 5 帧时会重置。8 位序号在丢 255 / 256 帧时会表现为重复 / 连续，仍需独立的时钟与中断保护。')}
{refs(src('Driver/Buffer.h','队列源码'),csvref('buffer'),csvref('buffer-trace'),csvref('startup-alt'),csvref('drift'),csvref('interpolation'),csvref('loss'))}
''')
