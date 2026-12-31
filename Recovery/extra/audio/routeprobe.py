import pathlib,sys
def read(f): return pathlib.Path(sys.argv[1]+'/Sources/'+f+'.swift').read_text()
def chunk(text,a,b): return text[text.index(a):text.index(b)]
usb=read('MenuApp/USB')
routes=read('MenuApp/AudioRoutes')
hub=read('MenuApp/Hub')
print('import Foundation\ntypealias AudioDeviceID = UInt32\nenum InputComponent { case ready, missing }')
print(read('RemoteCore/MicModel'))
print(chunk(read('RemoteCore/Gestures'),'public struct Shutter:', '/// No wall-clock timer'))
print(chunk(usb,'final class USB', '    var changed:')+'}')
print(chunk(routes,'nonisolated struct Receiver:', '/// Observe IO'))
print('class AudioRoutes {\n'+chunk(routes,'    nonisolated enum PlaybackRisk:', '    private(set) var state = Snapshot')+'}')
print('''
let preference = Preference.usb
let microphoneAllowed = true
let monitoring = true
var usbInventory = USB.Inventory.single(location: 33, instance: 12)
var stream: AudioRoute?
var link: Link?
var audio = AudioRoutes.Snapshot(virtualID: 71, virtualWritable: true, virtualRunning: true, component: .ready)
var checkedReceiver: USB.Inventory?
let usbState = USB.State.needsAccess
let radioState = USB.State.off
func clearPractice() {}
enum Pace { case normal }
let pace = Pace.normal
struct Input { func reset(_ p: Pace, changedDevice: Bool) {} }
let input = Input()
var resets=0
@MainActor func resetStream() { resets += 1;stream=nil }
var usbAttached: Bool { usbInventory.attached }
'''+chunk(hub,'    private var receiverAudioCandidate:', '    // The badge')+'''
@MainActor func refresh(_ inventory: USB.Inventory) {
    let name = "Wireless Mic Rx"
    let uid = "usb-fixture"
    guard case .single(_,_,_,let instance) = inventory else { preconditionFailure() }
    audio.receiver = '''+routes.split('return (Receiver(uid: uid, name: name')[1].split(', device)')[0].join(['Receiver(uid: uid, name: name',''])+'''
'''+chunk(hub,'        if inventory != usbInventory {','        microphoneAllowed = ReceiverAudio.allowed')+chunk(hub,'        let next = audio.controlLink(','        setControlLink(next,')+'''
        link = next
'''+chunk(hub,'        var desired = audio.route(', '        if let failedRoute {')+'''
        guard stream != desired else { print(instance,link as Any,"same stream NO reset"); return }
        stream=desired
        resets += 1
        print(instance,link as Any,"new stream",stream as Any)
}
refresh(.single(location:33, instance:12))
refresh(.single(location:33, instance:13))
print("cycles",resets)
''')
