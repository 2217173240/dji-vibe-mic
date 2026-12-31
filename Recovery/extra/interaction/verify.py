from pathlib import Path
import json, re, subprocess, sys
p=Path("Replay/Platform.swift").read_text()
s=Path('tree/Sources/MenuApp/Keyboard.swift').read_text()
for start,end in [('struct Focus {','    static func activity()'),('    static let doubleTapDelays','    struct Playback {'),('    private static func postRelease','    /// Only the settings window'),('    func blockedReason(at end:', '\n}\n')]:
    i=s.index(start)
    assert s[i:s.index(end,i)] in p
for name in ['Interaction','BeatTimeline']:
    assert Path('Replay/'+name+'.swift').read_bytes()==Path('tree/Sources/MenuApp/'+name+'.swift').read_bytes()
for name in ['BeatTests', 'SinglePressTests', 'InteractionTests', 'CalibrationTests', 'ReconnectTests', 'ReceiverPracticeTests']:
    raw=Path('tree/Tests/MenuAppTests/'+name+'.swift').read_text()
    tested=Path('ReplayTests/'+name+'.swift').read_text()
    for m in re.finditer(r'^@(?:MainActor @Test|Test).*?(?:\n)?func ',tested,re.M):
        begin=m.start()
        assert tested[begin:tested.index('\n}',begin)+2] in raw
    print('test methods matched',name,tested.count('@Test'))
for name in ['extended.log']:
    body=Path(name).read_text()
    count=re.search(r'✔ Test run with (\d+) tests in 0 suites passed', body)
    assert count and int(count.group(1)) == 102 and '✘' not in body, name
    print(name,int(count.group(1)))
    if name=='extended.log':
        for prefix, n in [('DELIVERY ',25),('RETRY ',4),('MENU ',6),('ENTRY ',9),('USB old then fresh 60',1),('BT old then fresh 60',1)]:
            c=sum(x.startswith(prefix) for x in body.splitlines())
            print(prefix,c)
            assert c==n, (prefix,n,c)
        for item in ['guard stillValid, !Task.isCancelled else {','let stillValid = validateSecondTap()']:
            assert item in p
        for item in ['visualAndPhysicalSlotsFollowOrder','practiceDelayDoesNotAffectUSBOrScreenTaps','practiceRequiresANewPhysicalPress','delayedUSBReleaseAcrossPracticeExitLeavesTheNextPressUsable']:
            assert ('✔ Test '+item+'(') in body
