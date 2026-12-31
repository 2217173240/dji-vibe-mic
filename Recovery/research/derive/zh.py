from tables import *
a=read('specifications.csv')
keys=list(dict.fromkeys(x['parameter'] for x in a))
labels='型号|三维尺寸|质量|无线调制|无线 EIRP|无线频率|蓝牙规格|蓝牙频率|蓝牙 EIRP|电池种类|电芯容量|能量|标称电压|充电输入|充电温度|工作温度|充电时长|续航|无线频率|套装回充|指向性|频响|最大声压级|3.5 mm 输入上限|等效噪声|监听输出|标称传输距离|无线频率|充电温度|充电时长|工作频率|单 TX 回充|监听输出|蓝牙 EIRP|最大文件传输速率|频响|无线调制|指向性|监听输出|更新保障至|内录时长|灵敏度|信噪比|采样率|位深|帧率|时码漂移|输入|输入口|输入电压|输出|输出口|输出电压'.split('|')
assert len(keys)==len(labels)==53
out=[]
for num,x in enumerate(a,1):
 i=keys.index(x['parameter'])
 g=x['product'];m=x['model'];raw=x['value']
 section={'Général':'整机','Timecode':'时码','Autres':'其他'}.get(m,m)
 v=re.sub(r'(?<=\d),(?=\d)','.',raw)
 v=v.replace(' à ','–').replace('Environ ','约 ').replace(' et 2 Mb/s',' / 2 Mb/s').replace(' à','').replace(' : ', ' ').replace(' :','').replace('Wi-Fi ','Wi-Fi ').replace('max.','上限').replace('Max 5 V','5 V 上限')
 cond=''
 if i==1:v=' × '.join(re.findall(r'\d+(?:\.\d+)?',v))+' mm'
 elif i==2:
  v=v.split(' (')[0]
  cond={'DMMT01':'不含磁吸夹','DMMT02':'不含磁吸夹和磁铁','DMMT03':'含磁吸前盖，不含磁吸夹和磁铁','DMMR01':'含接口盖','DMMR03':'含接口盖','DMT03':'含磁铁'}.get(m,'仅充电盒' if 'uniquement' in raw else '')
 elif i in [4,5,8,18,27,30]:
  if 'Wi-Fi' in raw:
   v=v.split(' La fréquence')[0].replace(' SDR ',' / SDR ')
   cond='适用频段和限值取决于当地法规'
  elif 'BR/EDR' in raw:v='BLE < 10 dBm / BR/EDR < 20 dBm'
  else:v=v.replace('2 400–2 483.5 MHz','2400–2483.5 MHz')
 elif i==10:v=v.replace('1 950','1950').replace('2 600','2600').replace('3 250','3250')
 elif i in [14,15,28]:
  v='–'.join(re.findall(r'-?\d+',raw.replace('- ','-')))+' °C'
 elif i in [16,29]:
  minutes=0
  for quantity,unit in re.findall(r'(\d+(?:\.\d+)?) (min|heure)',v):
   minutes+=float(quantity)*(60 if unit=='heure' else 1)
  assert minutes
  v='约 %g min'%minutes
 elif i==17 and m=='ASB01':v='约 1.8 次';cond='同时给三台设备充满'
 elif i==17:
  v='约 '+re.search(r'(\d+(?:\.\d+)?) heure',v)[1]+' h'
  cond={'mic-mini':'1 TX + 1 RX，近距离、无干扰、降噪关，接相机','mic-mini-2':'2 TX + 1 RX，近距离、无干扰、降噪关，接相机',
    'mic-mini-2s':'2 TX + 1 RX，近距离、无干扰，接相机'+('，降噪和内录关' if m=='DMMT03'else''),
    'mic-2':'2 TX + 1 RX，关闭内录等功能','mic-3':'2 TX + 1 RX，近距离、无干扰，关闭降噪和内录等功能，接相机'}.get(g,'')
 elif i==19:
  v='约 '+{'DMMC01':'3.6','DMMC02':'3.6','DMMC03':'3.2','DMC02':'2','DMC03':'2.4'}[m]+' 次'
  cond='充电盒满电，同时给 2 TX + 1 RX 充满'
 elif i in [20,37]:v='全指向'
 elif i in [21,35]:
  v='低切关 '+{'mic':'50','mic-2':'50'}.get(g,'20')+' Hz–20 kHz / 开 '+('150' if g=='mic'else'100')+' Hz–20 kHz'
  if g=='mic-3':cond='编码模式。无损模式两种上限均为 24 kHz'
 elif i==22:
  if '%' in v:v='126 dB SPL @ 1% THD / 130 dB SPL @ 10% THD'
  else:v=v.replace('NPA','SPL')
 elif i==23:v=v.replace('DHT','THD')
 elif i==26:
  cond='户外开阔、无遮挡、无干扰。不能套用到电脑蓝牙'
  if g in ['mic-mini-2','mic-mini-2s']:v='400 m / 300 m / 200 m';cond+='。依次为套装接收器、手机版绿灯、手机版蓝灯，须按配对组合核对'
  elif g in ['mic','mic-2']:v='250 m（FCC）/ 160 m（CE）'
  elif g=='mic-3':v='400 m';cond+='。无损模式关'
  else:v='400 m'
 elif i==31:v='约 '+('1.3' if '1,3' in raw else '1.5')+' 次';cond='单 TX'
 elif i in [32,38]:
  v=re.search(r'(\d+) mW',raw)[0]+' @ 1 kHz, 32 Ω'
  cond='手机版接收器' if i==32 else ''
 elif i==34:v='约 34 MB/s'
 elif i==36 and 'Wi-Fi' in v:v='Wi-Fi 802.11 a/b/g/n/ac/ax / SDR'
 elif i==39:cond='本次地区页面原字段，日期格式原样保留'
 elif i==40:v='24 bit 单/双文件 57.3 / 28.6 h，32 bit float 单/双文件 43.0 / 21.5 h'
 elif i==41:v='−36 ± 1 dBV @ 1 kHz, 94 dB SPL'
 elif i==44:v='32 bit float / 24 bit'
 elif i==46:v='0.5 ppm，24 h 小于 1 帧';cond='厂商时码声明，不能推导 USB 音频采样时钟容差'
 elif i==49:v='≤ +6 dBu'
 if v=='-':v='未列值'
 if v.startswith('-'):v='−'+v[1:]
 assert len(v)<390,(i,v)
 out.append(dict(row=num,product=g,model=section,field=labels[i],value=v,condition=cond,
         parameter_fr=keys[i],source=x['key'],url=x['dji'],sha256=x['sha256']))
for row in out:
 if row['product']=='mic-mini-2' and row['field']=='最大声压级':
  row['condition']='法语移动页未注 THD。中英规格快照列 1% THD，详见 acoustic.csv'
emit('specs-zh.csv',out)
