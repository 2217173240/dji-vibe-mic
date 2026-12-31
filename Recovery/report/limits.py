from base import *
def prefixchart():
    X=lambda t:105+t*4.92
    s=rect(X(40),19,X(90)-X(40),79,'#eaf6f3',0)+label(X(40)+6,14,'40 ms 开始交付',green,'start',11,True)
    for y,name,arr in [(44,'等长输入',[20,40,60,80,100]),(83,'混合输入',[20,40,88])]:
        s+=label(3,y+4,name,ink,'start',12,True)+line(93,y,X(104),y,'#a8bcbc',1.1)
        for t in arr:
            s+=circle(X(t),y,5,orange if t==88 else green)+label(X(t),y-10,t,ink,'middle',11.5)
    s+=line(X(80),55,X(80),105,orange,1.8,'4 2')+label(X(80),120,'80 ms 必须填好下一轮',orange,'middle',11.5,True)
    return svg(125,s,'圆点表示整批可用的时间，单位 ms。混合输入的第三批为 1,920 个采样，比采集完成晚 8 ms。')
def cases():
    r=D['startup-bounds'];rows=[]
    for d in [0,1,2.5,5,7.5,10,15,20]:
        v=[x for x in r if float(x['added_burst_cap_ms'])==d]
        def count(k,g=''):
            return sum(int(x[k])for x in v if not g or x['grid']==g)
        rows.append([f'{d:g}',f"{count('gaps','original'):,}",f"{count('gaps','holdout'):,}",f"{count('cleared_gaps'):,}",f"{count('later'):,}",f'''{max(float(x['max_shift_ms'])for x in v):.2f}'''])
    return table('增量上限 ms|原组有缺口|新组有缺口|共消除|启动变慢|最大多等 ms',rows,[18,18,18,14,14,18],True)
sheet('15　 /　 STARTUP','预填的物理下限','读得再慢，也要等到下一批样本','两条输入流都先到两批 960 个采样。在 40 ms 启动时，无法预知下一批是否变长。',f'''
{prefixchart()}
<p>每轮需要 480 个采样。80 ms 这一轮必须交付到 90 ms，从启动算起共需 2,400 个输出。混合流到此刻只有 1,920 个输入样本。线性插值还需右侧相邻点，读速即使降至允许的最低值 0.998，也只能连续给出 1,923 个输出。</p>
{formula('可连续输出数上限 = ceil(max(0, 已到样本数 − 1) / 0.998)\n至少缺 2400 − 1923 = 477 个采样　·　等效时长 477 / 48 = 9.9375 ms')}
<p class="note">固定回调时刻、不跳样、不重放、不合成音频时，启动至少要推迟 9.9375 ms 才可能避开此缺口。下一批虽在 8 ms 后到达，已赶不上这轮。实际 C 队列含重新预填共输出 1,440 个零样本（30 ms）。等长对照无缺口。</p>
<h3>24,000 个一秒场景，逐一比较 8 种设置</h3>
{cases()}
<p class="note">两组各 12,000 例，新组更换种子、块大小与相位。仅对不等长起始队列提高突发长度估计，封顶 40 ms。与上一页原组有重叠。</p>
{info('5 ms 设置消除 246 个有缺口的场景，延后 3,870 个场景。这些设置都无法提前识别所有后来才变长的流。等待实测分布后再选默认值。')}
{refs(src('Driver/Buffer.h','pull 与双点插值'),csvref('startup-prefix'),csvref('startup-bounds'),csvref('startup-alt'))}
''')
