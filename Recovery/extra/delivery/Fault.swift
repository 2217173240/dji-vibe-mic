import Foundation
@MainActor
final class FaultCase {
    enum Change: CaseIterable {case none, normalFlags, denied, secure, window, swappedPID, modifier, click, typed, scroll, late, firstLookup, cancel, wrapped}
    var time=1000, steps=0, sawFault=false
    var stamp:[UInt32]=[1,0,0,0,0,4294967294,0]
    var allowed=true, secure=false, noModifiers=true
    var pid:Int32=23
    var window:UInt32=42
    var records=[String](), statuses=[DeliveryStatus]()
    let change:Change
    init(_ change:Change){ self.change=change }
    var focus:Focus { Focus(pid:pid,window:window,inputStamp:stamp) }
    func duringLookup() {
        guard !sawFault else {return}
        sawFault=true
        time += 45
        switch change {
        case .none, .firstLookup: break
        case .normalFlags: stamp[5] &+= 2
        case .denied: allowed=false
        case .secure: secure=true
        case .window: window=50
        case .swappedPID: pid=25
        case .modifier: noModifiers=false
        case .click: stamp[0] &+= 1
        case .typed: stamp[3] &+= 1
        case .scroll: stamp[6] &+= 1
        case .late: time += 55
        case .cancel: Focus.releasePendingKeys()
        case .wrapped: stamp[5] &+= 3
        }
    }
    func run() async -> Bool {
        defer {Focus.releasePendingKeys()}
        let control=Focus.Playback(now:{self.time},sleep:{ n in self.time += n;self.steps+=1 },
              current:{_ in self.focus},authorized:{self.allowed},secureInput:{self.secure},
              activity:{self.stamp},frontmostPID:{
                 if self.change == .firstLookup && self.steps==0 {self.stamp[3] &+= 1}
                 return self.pid
              },modifiersEmpty:{self.noModifiers},
              foregroundWindow:{ _ in self.duringLookup(); return self.window },
              post:{self.records.append($0.name)})
        focus.send(Shortcut(),playback:control){self.statuses.append($0)}
        for _ in 0..<100 where statuses.isEmpty {await Task.yield()}
        let correct:DeliveryStatus = switch change {
        case .none,.normalFlags: .posted
        case .denied: .denied
        case .secure: .secure
        case .window,.swappedPID: .window
        case .modifier,.click,.typed,.scroll,.wrapped,.firstLookup: .activity
        case .late,.cancel: .interrupted
        }
        let expected = correct == .posted ? ["d1","u1","d2","u2"] : (change == .firstLookup ? [] : ["d1","u1"])
        let ok=statuses == [correct] && records==expected
        print(ok ? "ok" : "FAIL",change,records,statuses,time)
        return ok
    }
}
@main struct Main {
    @MainActor static func main() async {
        var failures=0
        for f in FaultCase.Change.allCases {
            if !(await FaultCase(f).run()) {failures+=1}
        }
        print("failures",failures)
        if failures>0 { exit(1) }
    }
}
