from tables import *
index={x['key']:x for x in read("pdf-index.csv")}
diagrams=[]
def add(k,model,group,lo,hi,about,boundary=''):
 d=index[k];assert 1<=lo<=hi<=int(d['pages'])
 diagrams.append(dict(model=model,type=group,pages=str(lo) if lo==hi else f'{lo}–{hi}',detail=about,limit=boundary,source=k,url=d['url']+'#page='+str(lo),sha256=d['sha256']))
for key,m in [('dji-32.pdf','DMMT02'),('dji-53.pdf','DMMT03')]:
 add(key,m,'配件尺寸图',1,1,'磁铁 Ø3.80 × 0.80 mm，R0.20，N52H，沿厚度方向充磁','两份图内容相同。不能由牌号推算实际夹紧力、声学净空或整机防水')
for key,m,w,mat in [('dji-35.pdf','DMMT02','26.19','PC'),('dji-54.pdf','DMMT03','26.22','PA')]:
 add(key,m,'配件尺寸图',1,1,f'磁吸前盖 {w} × 26.13 mm，{mat}，两枚 N52H，点胶装配。原图标明极性，0.15、0.10 见 A-A、B-B 剖面','图中剖面标注不等于统一公差。与 TX 外廓不同，不能据此保证配件互换')
for key,model,n1,n2,text in [
 ('dji-17','DMMT01',5,6,'TX 电量和状态灯、电源与配对键、拾音位置'),
 ('dji-17','DMMR01',6,7,'RX 增益拨轮、指示灯、配对与输出接口'),
 ('dji-17','DMMC01',8,8,'收纳和充电指示灯'),
 ('dji-10','DMMR02',5,6,'手机版接收器、O/L/H 拨档、USB-C 与监控接口'),
 ('dji-10','DMMR02',7,10,'安装、两种接收模式、配对及升级'),
 ('dji-27','DMMT02',5,6,'TX 部件及指示灯'),
 ('dji-27','DMMR01',6,7,'Mini 2 套装的标准 RX'),
 ('dji-27','DMMC02',8,8,'充电盒接口与指示灯'),
 ('dji-46','DMMT03',5,6,'TX 录制、降噪、配对和指示灯'),
 ('dji-46','DMMR03',6,7,'RX 声道、状态灯和录音控制'),
 ('dji-46','DMMC03',8,8,'充电盒、充电和数据接口'),
 ('dji-46','DMMR03',11,14,'混连、连接方式及四声道条件'),
 ('dji-03','DMMR02',1,1,'手机版接收器跨型号兼容表'),
 ('extra-20','AST01 / ASR01 / ASB01',4,7,'原版 Mic 部件、指示灯、接口与充电盒（中文）'),
 ('extra-24','DMT02 / DMR02 / DMC02',5,9,'Mic 2 部件、接口、充电盒（中文）'),
 ('extra-23','DMT03 / DMR03 / DMC03',5,8,'Mic 3 部件、接口、充电盒（中文）'),
 ('extra-23','DMT03',18,18,'Mic 3 手机蓝牙示意名称 DJI-MICX-XXXX（中文），不能确定 Mac 命名'),
 ('extra-34','DMT03',20,20,'Mic 3 手机蓝牙示意名称 DJI-MICX-XXXX（英文），不能确定 Mac 命名'),
 ('extra-31','DMMT02',12,12,'Mic Mini 2 手机蓝牙通用名称示意'),
 ('extra-05','AST01 / ASR01 / ASB01',4,7,'原版 Mic 部件、屏幕、接口、充电盒'),
 ('extra-08','DMT02 / DMR02 / DMC02',5,9,'Mic 2 部件、接口、充电盒'),
 ('extra-01','DMT03 / DMR03 / DMC03',5,8,'Mic 3 部件、接口、充电盒')]:
 add(key+'.pdf',model,'官方部件或使用图表',n1,n2,text,'外观、接线或操作依据，不含 PCB 网表')
for k,doc in index.items():
 if not doc['source'].startswith('FCC'): continue
 role=doc['kind']
 note=dict([('Internal-Photos','拆开后的部件、基板与电池位置'),('External-Photos','机壳各面及接口'),('Label','产品铭牌和布置'),('Test-Setup-Photos','测试条件与设备相对位置'),('Letter','资料公开范围和保密申请')]).get(role)
 if note:
  add(k,doc['model'],{'Internal-Photos':'内部照片','External-Photos':'外部照片','Label':'铭牌图','Test-Setup-Photos':'测试布置','Letter':'保密披露'}[role],1,int(doc['pages']),note,'FCC 申请展品镜像，送测样机不能代表全部零售版本')
for x in ['7718313','7718395','8751342','8915541','8916015','8299508','8295703','6862435','7038907']:
 k=next(k for k in index if k.endswith(x+'.pdf'))
 add(k,index[k]['model'],'天线测试图表',1,int(index[k]['pages']),'天线规格、增益或方向图','单件测试条件。人体遮挡和环境多径另计')
for x in ['8751484']:
 k=next(k for k in index if k.endswith(x+'.pdf'))
 add(k,index[k]['model'],'射频测试布置',1,int(index[k]['pages']),'SAR 配置和测试照片','按原报告中的距离与姿态解读')
for key,model,detail in [
 ('part-BES-brief1.pdf','BES2800HP','原厂简版手册与系统框图，可选功能需另证'),
 ('part-sky.pdf','SKY66112-11','RF 前端原厂框图、引脚和评估电路'),
 ('part-tca.pdf','TCA9535','GPIO 扩展器功能框图与应用电路'),
 ('part-SC89620-EVM.pdf','SC89620 EVM','充电评估板接线与电路'),
 ('part-GD32L233xx.pdf','GD32L233xx','微控制器外设与封装'),
 ('part-Mic2-NAU85L40B.pdf','NAU85L40B','音频 ADC 系列框图与典型应用，后缀不同'),
 ('part-Mic2-AudioOpAmp.pdf','TP2412','运放数据及典型应用'),
 ('part-YJQ1216A-mirror.pdf','YJQ1216A','MOSFET 引脚及电气曲线，第三方分发')]:
 add(key,model,'器件参考图',1,int(index[key]['pages']),detail,'器件级资料，不能据此认定大疆板上接线或工作点')
emit('drawings.csv',diagrams)
notes=[]
for product,k,tags in [
 ('Mic Mini','dji-14',['修复已知问题','稳定性及修复','相机适配器兼容及修复','稳定性及修复']),
 ('Mic Mini 2','dji-29',['修复已知问题']),
 ('Mic Mini 2S','dji-51',['修复已知问题','增加华为智慧生活支持','默认开启防爆音及修复']),
 ('Mobile RX','dji-07',['增加 Mini 2 支持及修复','稳定性、手机兼容及修复']),
 ('Mic','extra-02',['自动关机、LED 选项等','发射器设置等']),
 ('Mic 2','extra-07',['均衡调校及修复','接收器弹窗、文件分割等','自动关机、按键降噪等']),
 ('Mic 3','extra-19',['修复已知问题','华为智慧生活支持','修复已知问题','无损状态图标等','传输稳定性及修复'])]:
 x=index[k+'.pdf']
 for n,(text,tag)in enumerate(zip(Path('txt',k+'.txt').read_text().split('\f'),tags),1):
  date=re.search(r'Date:?\s*(20\d+\.\d+\.\d+)',text)[1]
  y,m,d=map(int,date.split('.'))
  fw=re.search(r'Firmware(?: Version)?:?\s*([vV][0-9.]+)',text)[1].upper()
  notes.append(dict(product=product,date=f'{y}-{m:02}-{d:02}',version=fw,selected_changes=tag,
                 pdf_page=n,key=x['key'],url=x['url']+'#page='+str(n),sha256=x['sha256']))
emit('firmware.csv',notes)
