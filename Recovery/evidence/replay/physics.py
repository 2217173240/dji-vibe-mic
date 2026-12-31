"""Low-level sanity checks using only published constants and explicitly labelled models.
No radio measurement, firmware access, real audio or system access.
"""
import csv, math, re, sys
from pathlib import Path
data=Path(__file__).resolve().parent.parent/'data'
out=Path(sys.argv[1]).resolve() if len(sys.argv)>1 else data
out.mkdir(exist_ok=True,parents=True)
def table(name):
    with (data/(name+'.csv')).open(encoding='utf-8-sig',newline='') as f: return list(csv.DictReader(f))
def emit(name,rows):
    with (out/(name+'.csv')).open('w',newline='',encoding='utf-8-sig') as f:
        w=csv.DictWriter(f,fieldnames=rows[0].keys(),lineterminator='\n');w.writeheader()
        for row in rows:
            w.writerow({k:f'{x:.11g}' if isinstance(x,float) else x for k,x in row.items()})
    print(name,len(rows))
db=lambda x:20*math.log10(x)
amp=lambda x:10**(x/20)
c=299792458
conditions=[('office','LOS',2,27,1.47,34.17,2.08,3.68),('office','NLOS',4,30,2.39,30.13,2.40,5.01),
            ('conference','LOS',2,21,1.56,30.47,2.23,2.92),('conference','NLOS',4,25,1.40,39.53,2.37,3.33),
            ('corridor','LOS',2,160,1.57,29.46,2.24,3.77),('corridor','NLOS',3,94,2.78,28.62,2.54,7.58),
            ('industrial','LOS',2,102,2.27,24.79,2.10,2.62),('industrial','NLOS',3,110,2.8,23.55,2.16,5.7)]
free=[]; indoor=[]
for f in [2402,2440,2480,5200,5800]:
    wavelength=c/(f*1e6)
    for d in [1,2,3,4,5,7,10,15,20,25,27,30,50,75,100,160,200,250,300,400]:
        loss=db(4*math.pi*d/wavelength)
        radius=math.sqrt(wavelength*d/4)
        free.append(dict(f_MHz=f,distance_m=d,lambda_m=wavelength,prop_us=d/c*1e6,FSPL_dB=loss,
                         first_Fresnel_mid_m=radius,sixty_pct_mid_m=.6*radius,
                         ideal_RX_if_16dBm_EIRP_0dBi=16-loss, ideal_RX_if_20dBm_EIRP_0dBi=20-loss))
        for zone,view,lo,hi,a,b,g,sigma in conditions:
            if lo<=d<=hi:
                nominal=10*a*math.log10(d)+b+10*g*math.log10(f/1000)
                indoor.append(dict(f_MHz=f,distance_m=d,environment=zone,view=view,range_min_m=lo,range_max_m=hi,
                    alpha=a,beta=b,gamma=g,sigma_dB=sigma,eq1_median_dB=nominal,free_space_dB=loss))
emit("free-space",free);emit("indoor",indoor)
# Sensitivity at the 1 kHz reference. No transfer to dBFS without an ADC and gain calibration.
acoustic=table('acoustic'); sound=[]
for r in acoustic:
    if not r['sensitivity_dBV_1kHz_94dBSPL']:continue
    s=float(r['sensitivity_dBV_1kHz_94dBSPL']);tol=float(r['tolerance_dB'])
    for spl in [50,60,65,70,80,90,94,100,110]:
        v=s+(spl-94)
        sound.append(dict(model=r['tx'],SPL_dB_1kHz=spl,p_Pa_RMS=.00002*amp(spl),theory_dBV=v,
            low_mVrms=amp(v-tol)*1000,mid_mVrms=amp(v)*1000,high_mVrms=amp(v+tol)*1000,noise_dBA=r['noise_dBA'],
            reference_sensitivity_dBV=s,tolerance_dB=tol,reference_SPL_dB=94,url=r['url'],sha256=r['sha256']))
emit("capsule",sound)
# Average equivalent power if the whole printed Wh were used. Not instantaneous current or conversion efficiency.
def val(s):
    return float(re.search(r'\d+(?:\.\d+)?',s)[0])
parts={}
for r in table('specs-zh'):
    parts.setdefault((r['model'],r['product']),{})[r['field']]=r
cells=[]
for (m,p),fields in parts.items():
    if '电芯容量' not in fields:continue
    cap,volts,wh=[val(fields[k]['value']) for k in ('电芯容量','标称电压','能量')]
    h=fields.get('续航',{})
    life=val(h['value'])if ' h' in h.get('value','') else None
    cells.append(dict(model=m,kit=p,mAh=cap,V=volts,calc_Wh=cap*volts/1000,published_Wh=wh,
        diff_mWh=cap*volts-1000*wh,nominal_h=life or '',equivalent_mW=wh*1000/life if life else '',
        equivalent_mA=cap/life if life else '',conditions=h.get('condition','') if life else '',url=fields['能量']['url'],sha256=fields['能量']['sha256']))
emit('energy',cells)
# Uniform relative phase: a pulse sampled every 110 ms, no latch or debounce.
sampling=[]
for duration in range(1,501):
    k,rem=divmod(duration,110)
    prob=lambda n: ((110-rem) if n==k else rem if n==k+1 else 0)/110
    hits=[len(range(phase,duration,110)) for phase in range(110)]
    assert all(abs(prob(i)-hits.count(i)/110)<1e-10 for i in range(6))
    sampling.append(dict(hold_ms=duration,period_ms=110,p0=prob(0),p1=prob(1),
                         p_multiple=(110-hits.count(0)-hits.count(1))/110,min_highs=k,max_highs=max(hits)))
emit('sampling',sampling)
# A delay spreads a sinusoid between adjacent input samples. DC and Nyquist excluded.
interp=[]
for f in [50,100,400,1000,2000,4000,6000,8000,12000,16000,18000,19000,20000,22000]:
    for j in range(41):
        z=j/40
        mag=math.hypot(1-z+z*math.cos(2*math.pi*f/48000),z*math.sin(2*math.pi*f/48000))
        if j==20: assert abs(mag-abs(math.cos(math.pi*f/48000)))<1e-12
        interp.append(dict(f_Hz=f,rate_Hz=48000,phase=z,amplitude=mag,gain_dB=db(mag)))
emit('interpolation',interp)
# Ideal coherent sums. The OS conversion matrix and actual path separation are unknown.
phase=[]
for dist in [.01,.03,.05,.08575,.1,.15,.2,.25,.343,.5,1,2]:
    delay=dist/343
    phase.append(dict(path_difference_m=dist,speed_mps=343,delay_ms=delay*1000,samples_48k=48000*delay,
                     first_null_Hz=.5/delay,null_spacing_Hz=1/delay))
emit('acoustic-path',phase)
storage=[]
for base in [1000,1024]:
    for bits in [24,32]:
        for nch in [1,2]:
            byte_rate=48000*bits*nch//8
            storage.append(dict(reported_size=14.5,assumed_base=base,rate_Hz=48000,bits=bits,tracks=nch,
                       payload_Bps=byte_rate,payload_MB_30min=byte_rate*1800/1e6,hours=14.5*base**3/byte_rate/3600,
                       GB_for_published_single_file_duration=byte_rate*(28 if bits==24 else 22)*3600/1e9 if nch==1 else ''))
emit('storage',storage)
drift=[]
for ppm in [-4000,-2500,-2000,-500,-200,-50,-25,0,25,50,200,500,2000,2500,4000]:
    sps=48000*ppm/1e6
    drift.append(dict(ppm=ppm,excess_samples_per_sec=sps,drift_ms_per_min=60*ppm/1000,
        seconds_for_480_samples_no_correction=480/abs(sps) if sps else '',
        min_residual_samples_per_sec_after_limit=max(0,abs(sps)-96)))
emit('drift',drift)
print("Ideal mean with a coherent -6 dB safety copy",db((1+amp(-6))/2),'dB')
print("Nominal LC3 payload",111*8*200,"bit/s; 5-frame envelopes",632*8*40,"bit/s")
assert abs(next(x['FSPL_dB']for x in free if x['distance_m']==400 and x['f_MHz']==2440)-92.24)<.03

