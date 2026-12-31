const form=byId('deviceForm');
function fieldResult(){
  const ready=byId('real').checked, out=byId('assessment'), download=byId('saveDraft'), draft=byId('draft');
  download.disabled=true;draft.hidden=true;draft.textContent='';out.className='info';
  const keys=['short','unplug','replug'];
  if(!ready){out.textContent='尚无实机记录。此页不会把任何模拟测试自动填为实机结果。';return}
  if(!byId('firm').validity.valid){out.textContent='固件使用三到四段数字，无法核实时请留空。';return}
  if(keys.some(k=>!byId(k).validity.valid)||!byId('hotkeys').value||!byId('vol').value){
    out.textContent='请完成三项实机计数，并注明快捷键与音量的实际表现。';return
  }
  const arr=keys.map(k=>Number(byId(k).value)),joined=arr.join(' / '), pass=joined==='1 / 0 / 1';
  const queued=byId('queued').value, keysent=byId('hotkeys').value, volume=byId('vol').value;
  const safe=queued!=='yes'&&keysent==='no';
  if(!pass||!safe)out.className='caution';
  out.textContent='计数 '+joined+(pass?' 符合 1 / 0 / 1。':' 偏离 1 / 0 / 1。')+
    (safe?'未记录真实快捷键。':'记录到实际操作，请停止启用快捷键并复核。')+
    (queued==='not tested'?'跨模式延迟释放仍未测。':'')+'系统音量变化单列。';
  draft.textContent=[
    'Windows 11 receiver Practice observation (manual hardware test)',
    'One DMMT01 + DMMR01, 2CA3:4011, M mode. Firmware: '+(byId('firm').value||'unknown')+'.',
    'Shortcut output off. Volume suppression off. One trial per case.',
    'Complete short press / unplug while held / first fresh press after ready: '+joined+' Practice pulses.',
    'Expected: 1 / 0 / 1. Count match: '+(pass?'yes':'no')+'.',
    'System volume change from the receiver: '+volume+'. Real shortcut in Practice: '+keysent+'.',
    'Delayed release after leaving Practice caused a live action: '+queued+'.'
  ].join('\n');
  draft.hidden=false;download.disabled=false;
}
form.onsubmit=e=>e.preventDefault();
form.oninput=fieldResult;
byId('clearField').onclick=()=>{form.reset();fieldResult()};
byId('saveDraft').onclick=()=>{
  fieldResult(); if(byId('saveDraft').disabled)return;
  const t=URL.createObjectURL(new Blob([byId('draft').textContent,'\n'],{type:'text/plain;charset=utf-8'}));
  const a=make('a','');a.href=t;a.download='issue-6-device-observation.txt';a.click();setTimeout(()=>URL.revokeObjectURL(t),1000);
};
form.reset();fieldResult();
