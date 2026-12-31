from pathlib import Path
h=Path('after/Sources/MenuApp/Hub.swift').read_text()
k=Path('after/Tests/MenuAppTests/KeyboardTests.swift').read_text()
def block(s,a,b):
 c=s.index(a)
 return s[c:s.index(b,c)]
focus=Path('tap/Focus.swift').read_text().replace('struct Focus {','''struct Focus {
    enum Access { case allowed, denied }
    static var auth = false
    static var calls = 0
    static var authorized:Bool { calls += 1; return auth }
''').replace('case window, posted','case window, audio, settings, none, posted')
Path('auth/Focus.swift').write_text(focus)
gate='''
import Foundation
import RemoteCore
struct App {let processIdentifier:pid_t=0}
struct NSWorkspace {static let shared = NSWorkspace();var frontmostApplication: App? {nil}}
struct Bindings {subscript(_ key:TapAction)->Shortcut {Shortcut()}}
struct DirectStatus {var active=false}
struct ReceiverState {var experimental=false}
struct Ready {
    var inputReady:Bool {virtualID != nil && virtualWritable && component == .ready}
    var bluetoothAvailable:Bool {inputReady}
    var receiver: Int? = nil
    var virtualRunning = false
    var virtualID: UInt32?
    var virtualWritable: Bool
    var component: Status
    enum Status {case ready}
}
final class Hub {
    let input:Interaction
    let audio:Ready
    var reading = true
    var link: Link? = .bluetooth
    var dictationOnly=false,paused=false,suspended=false,practicing=false,menuVisible=false,showingGuide=false,reloadingAudio=false,practiceListening=false,microphoneAllowed=false
    var dictation=DirectStatus()
    var editing:Int?,calibration:Int?,audioError:Int?,checkedReceiver:Int?,stream:Int?
    var calibratedDelay:Int?=550
    var result:TapAction?
    var resultIndex=0
    var usbInventory=0
    var requiresReceiverCheck:Bool {false}
    var lastDelivery:DeliveryStatus = .none
    var sent=0,read=0,snapshots=0
    let bindings=Bindings()
    var readAccess:()->Focus.Access={.allowed}
    init(input: Interaction, initialAudio: Ready) { self.input=input; self.audio=initialAudio }
    func recordDelivery(_ s: DeliveryStatus){lastDelivery=s}
    func sendShortcut(_ f: Focus,_ s: Shortcut,_ complete: (DeliveryStatus)->Void) {sent+=1; complete(.posted)}
'''+block(h,'    var requiresCalibration:', '    var requiresReceiverCheck:')+block(h,'    var hasAudioPath:','    /// Connection status')+'''
    func prepareControls(){
'''+block(h,'        input.canSend = {','        input.selectorVisible =')+block(h,'        input.onResult = {','    func start()')+'}\n'
gate+='''
final class FakeDoubleTap {
 let focus=Focus(pid:5,window:6,inputStamp:Array(repeating:0,count:7))
 var time=1000
}
'''+block(k,'@MainActor private func sendBluetoothStopPress(', '@MainActor private func testDictationSession')+'''
@main struct Test {
    static func main() {
        for method in ["original","fixture", "ready"] {
            for auth in [false,true] {
                Focus.auth=auth; Focus.calls=0
                let fake = FakeDoubleTap()
                let input = Interaction(now: {fake.time})
                let hub = Hub(input: input, initialAudio: .init(virtualID: 1, virtualWritable:true, component:.ready))
                hub.readAccess = { .allowed }
                hub.prepareControls()
                input.captureFocus = {_,_ in hub.snapshots+=1; return fake.focus}
                input.directDictation = { .stop(DictationSession(client:1)) }
                input.reset(.normal,changedDevice:true)
                if method == "fixture" {input.canSend = {true}}
                if method == "ready" {hub.reading=false}
                var tick=0
                sendBluetoothStopPress(input:input, fake:fake, tick:&tick, triggered: { hub.sent>0 })
                print(method,"simulated OS authority",auth,"real permission reads",Focus.calls,"focus snapshots",hub.snapshots,"fake sequences",hub.sent,"status",hub.lastDelivery)
                precondition(hub.sent == ((method=="original" && !auth) ? 0 : 1))
            }
        }
    }
}
'''
gate=gate.replace('hasAudioPath && Focus.authorized','hasAudioPath && (reading ? Focus.authorized : readAccess() == .allowed)')
Path('auth/Gate.swift').write_text(gate)
