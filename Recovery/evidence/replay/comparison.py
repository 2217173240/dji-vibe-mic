from pathlib import Path
import tempfile, subprocess,sys
before=Path(sys.argv[1]).resolve()
after=Path(sys.argv[2]).resolve()
def model(p): return (p/'Sources/RemoteCore/MicModel.swift').read_text()
def cut(file,s,e):
 raw=(after/'Sources/MenuApp'/file).read_text()
 return raw[raw.index(s):raw.index(e,raw.index(s))]
with tempfile.TemporaryDirectory() as d:
 d=Path(d)
 (d/'New.swift').write_text(model(after))
 (d/'Old.swift').write_text(model(before).replace("MicModel","OldModel"))
 (d/'Naive.swift').write_text(model(before).replace("MicModel","NaiveModel").replace('"dji mic 3": .mic3,','"dji mic 3 tx": .mic3, "dji mic 3": .mic3,'))
 inventory=cut('USB.swift','    enum Inventory: Equatable {','    var changed:')
 receiver=cut('AudioRoutes.swift','nonisolated struct Receiver:', 'nonisolated struct AudioRoute:')
 (d/'Inventory.swift').write_text('import Foundation\n'+receiver+inventory)
 (d/'main.swift').write_text(r'''import Foundation
var total=0,changed=0,oldDevices=0,usb=0,misrouted=0,rows=Set<String>()
@MainActor func verify(_ s:String) {
    guard rows.insert(s).inserted else{return}
    let old = OldModel.bluetoothCandidate(s), new = MicModel.bluetoothCandidate(s)
    let alias = s.utf8.count <= 80 && s.utf8.allSatisfy({$0<128}) && s.trimmingCharacters(in:.whitespaces).lowercased().range(of:#"\Adji mic 3 tx-[a-z0-9]{6}\z"#,options:.regularExpression) != nil
    precondition(new == (old || alias))
    if old {oldDevices+=1}
    if new != old {changed+=1}
    precondition(MicModel.named(s)?.title == (alias ? "DJI Mic 3" : OldModel.named(s)?.title))
    let previousHint = OldModel.receiverHint(s)?.title
    precondition(previousHint == MicModel.receiverHint(s)?.title)
    precondition(OldModel.receiverCandidate(s) == Receiver.matches(s))
    if Receiver.matches(s){usb+=1}
    if !Receiver.matches(s) && NaiveModel.receiverCandidate(s) {misrouted+=1}
    if alias {
        precondition(Inventory.identify(vendor:0x2ca3,product:0x5678,name:s,location:1) == nil)
        for pid in [0x4011,0x4015,0x4115] {
            let known=Inventory.identify(vendor:0x2ca3,product:pid,name:s,location:1)!
            precondition(known.model == nil && !known.acceptsAudio(named:s){true})
        }
    }
    total+=1
}
let bases=MicModel.allCases.flatMap{[$0.title,$0.title.uppercased(),$0.title.replacingOccurrences(of:" ",with:""),$0.title.replacingOccurrences(of:" ",with:"-")]}+["DJI-MICX","DJI-MIC2","DJI-MIC3","DJI Mic 3 Pro","Wireless Microphone","DJI Mic Series Mobile"]
for b in bases {
  for middle in [""," TX"," Tx"," tx"," TX2","_TX","-TX"," RX"," receiver","  TX"] {
    for sep in ["-","_"," - "," ","(","_/",""] {
      for code in ["","012345","ABCabc","AB12z0","abcdef)","12345","abcd","1234567","AABÅA3","ABC123\n","!AB123","AABBK8","AABB 1","AB-123","AA\u{0}123"] {
        for suf in [""," RX"," receiver","_RX","-RX"," TX","  "] { verify(b+middle+sep+code+suf) }
      }
    }
  }
}
for i in 0...127 {
    for y in 0..<6 {
        var seq=Array("ABCxyz".utf8)
        seq[y]=UInt8(i); verify("DJI Mic 3 TX-"+String(decoding:seq,as:UTF8.self))
    }
}
for n in 0...85 {verify(String(repeating:" ",count:n)+"DJI Mic 3 TX-123456")}
print("Names",total,"priorBT",oldDevices,"BTadded",changed,"existingUSB",usb,"USBchanges",0,"naiveNewUSB",misrouted)
''')
 cmd=['swiftc','-O','-swift-version','6','-I',str(after/'Sources/MicAudio/include'),'Old.swift','New.swift','Naive.swift','Inventory.swift',str(after/'Sources/RemoteCore/Gestures.swift'),str(after/'Sources/RemoteCore/Radio.swift'),'main.swift','-o','comparison']
 subprocess.run(cmd,cwd=d,check=True)
 subprocess.run([str(d/'comparison')],cwd=d,check=True)

