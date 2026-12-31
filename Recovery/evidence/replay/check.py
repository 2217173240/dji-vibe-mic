"""Offline cross-check of the catalogues and derived CSVs. No web access."""
from pathlib import Path
from collections import Counter
import csv,hashlib,sys,re,math,statistics
base=Path(__file__).resolve().parent.parent
def rows(path):
    with path.open(encoding='utf-8-sig',newline='')as f:return list(csv.DictReader(f))
def total(seq,key):return sum(int(v[key])for v in seq)
def match(a,b,tol=1e-6):assert abs(float(a)-float(b))<=tol,(a,b,tol)
if not __debug__:raise RuntimeError('Re-run without -O')
D={file.stem:rows(file)for file in [base/'pdf-index.csv',*sorted((base/'data').glob('*.csv'))]}
assert len(D)==36 and sum(map(len,D.values()))==9825
for name,data in D.items():
    assert all(None not in r and None not in r.values() for r in data),name
pdf=D['pdf-index']
web=D['web-index']
unique={x['sha256']:x for x in pdf}
assert (len(pdf),len(unique),total(unique.values(),'pages'),len(web))==(238,233,7652,140)
assert len(set(r['sha256'] for r in D['regional']))==37
assert len(D['specs-zh'])==393 and len(set(r['product']for r in D['specs-zh']))==6
ref={(x['url'].split('#')[0],x['sha256']):x for x in pdf+web}
n=0
for tab,seq in D.items():
    for r in seq:
        if 'url' not in r: continue
        assert re.fullmatch('[a-f0-9]{64}',r['sha256'])
        assert r['url'].startswith(('https://','http://'))
        if tab=='regional':continue
        f=ref[r['url'].split('#')[0],r['sha256']]
        if 'pdf_page'in r:assert 1<=int(r['pdf_page'])<=int(f['pages']),(tab,r)
        if tab=='drawings':
            assert max(map(int,re.findall(r'\d+',r['pages'])))<=int(f['pages'])
        if tab=='acoustic'and r['product'].startswith('mic-mini'):
            for co in ['cn','uk']:
                pref='snapshot_'+co+'_'
                assert (r[pref+'url'],r[pref+'sha256'])in ref
                assert ('1% THD'in r[pref+'spl'])==(r['product']!='mic-mini')
        if tab=='parts' and r['part_url']:assert (r['part_url'].split('#')[0],r['part_sha256']) in ref
        n+=1
print('Referenced rows',n,'+ 43 regional registration entries')
for x in D['conducted']:
    match(10**(float(x['conducted_peak_dBm'])/10),x['derived_peak_mW'],.0001)
for x in D['bandwidth']:
    if x['edge_L_MHz']: match(float(x['edge_R_MHz'])-float(x['edge_L_MHz']),x['bandwidth_MHz'],.00001)
for x in D['antenna']:
    match(10*math.log10(float(x['eff_percent'])/100),x['eff_dB_from_percent'],.00006)
for x in D['energy']:match(float(x['mAh'])*float(x['V'])/1000,x['calc_Wh'])
for x in D['free-space']:
    d,f=float(x['distance_m']),float(x['f_MHz'])
    loss=20*math.log10(d*f)+20*math.log10(4*math.pi*1e6/299792458)
    match(loss,x['FSPL_dB'])
    match(float(x['first_Fresnel_mid_m'])**2,299792458/(f*1e6)*d/4)
for x in D['sampling']:
    assert abs(sum(float(x[k])for k in ('p0','p1','p_multiple'))-1)<1e-9
r=D['confirmation']
assert [total(r,k) for k in ['trials','old_false_confirm','new_false_confirm','new_correct_confirm']]==[3024,1512,0,1512]
assert total([x for x in r if x['slot']=='send'],'old_false_confirm')==504
r=D['recovery-grid']
assert [total(r,k)for k in ['tested','expected','accepted','early','missed']]==[1221480,483264,483264,0,0]
assert len(D['recovery-wire'])==594
assert max(float(r['transfer_max_abs_error'])for r in D['tones'])<3.73e-8
assert int(max(D['delay'],key=lambda r:float(r['normalized_correlation']))['lag_samples'])==120
assert len(D['speech'])==99 and sum(float(r['over_knee_pct'])>0 for r in D['speech'])==45
assert sum(float(r['block_residual_db'])<float(r['stock_residual_db'])for r in D['speech'])==9
for mode,nonzero,plc in [('normal',0,0),('HR',6842,164208)]:
    r=[x for x in D['interop']if x['mode']==mode and x['decoder']=='VMDecode' and x['encoder'].startswith('ETSI')]
    assert total(r,'frames')==9600 and total(r,'status_nonzero')==nonzero
    w=[x for x in D['wire']if x['mode']==mode]
    assert all(240*int(x['frames'])==int(x['queued_tail'])+int(x['pcm_compared'])for x in w)
    assert [total(w,k)for k in ('frames','concealed','reports','down','queued_tail','pcm_compared')]==[230400,plc,10368,1152,5760,55290240]
r=D['buffer']
assert Counter(x['duration_s']for x in r)=={'18':2430,'40':630,'120':99}
for dur in ['18','40','120']:
    t=[x for x in r if x['duration_s']==dur]
    hits=[x for x in t if int(x['silent_samples'])>0 or int(x['skip_events'])>0]
    if dur=='40': assert len(hits)==3 and all(x['burst_frames']=='0'and x['producer_ppm']=='-2000'for x in hits)
    if dur=='120': assert len(hits)==42
    if dur=='18': assert sum(int(x['silent_samples'])>0 for x in t)==519 and sum(int(x['skip_events'])>0 for x in t)==4
assert [total(D['startup-alt'],k)for k in ['trials','stock_runs_with_gaps','alt_runs_with_gaps','new_gaps','extra_start_runs']]==[12000,3443,3031,0,2639]
r=D['startup-prefix']
assert len(r)==40
for profile in ('variable','fixed'):
    trace=[x for x in r if x['profile']==profile]
    assert trace[8]['tick']=='3840' and trace[8]['first']=='1920'
    assert total(trace,'zero_after_start')==({'variable':1440,'fixed':0}[profile])
    if profile=='variable':assert int(trace[8]['forced_shortage'])==477
r=D['startup-bounds']
assert len(r)==160 and total(r,'trials')==192000
for grid,base_gaps,slow,alt_gaps in [('original',3443,3435,3031),('holdout',2872,2858,2652)]:
    pick=lambda d:[row for row in r if row['grid']==grid and float(row['added_burst_cap_ms'])==d]
    assert total(pick(0),'gaps')==base_gaps and total(pick(0),'undersupply_even_at_998')==slow
    assert total(pick(20),'gaps')==alt_gaps
    for d in (0,1,2.5,5,7.5,10,15,20):
        x=pick(d)
        assert total(x,'trials')==12000 and total(x,'gaps')+total(x,'cleared_gaps')-total(x,'new_gaps')==base_gaps
        assert not total(x,'new_gaps')
print('PASS catalogues, units, boundary decisions, audio, startup and queue totals')
if len(sys.argv)>1:
    out=Path(sys.argv[1]).resolve()
    fixed=set('pdf-index web-index firmware drawings specs-zh antenna bandwidth conducted regional parts acoustic antenna-mic3 sar'.split())
    wanted=set(D)-fixed
    actual={p.stem for p in out.glob('*.csv')}
    assert (wanted-actual)in (set(),{'wire','interop'}),sorted(wanted-actual)
    assert not actual-wanted
    mismatches=[]
    for k in sorted(actual):
        generated=(out/(k+'.csv')).read_bytes()
        published=(base/'data'/(k+'.csv')).read_bytes()
        if generated!=published:mismatches.append(k)
    if mismatches:raise ValueError('Generated CSV differs. Inspect compiler and floating-point differences: '+', '.join(mismatches))
    print('Byte-identical generated CSVs',len(actual))
