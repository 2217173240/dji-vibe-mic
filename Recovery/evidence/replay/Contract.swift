import Foundation
import RemoteCore

nonisolated func uptimeMS() -> Int { fatalError("Missing injected clock") }
enum DeliveryStatus { case window }
enum DictationSession: Equatable {}
struct Focus {
    var validateSecondTap: @MainActor () -> Bool = { true }
    static func current(since: Int?, blocked: (DeliveryStatus) -> Void) -> Focus? {
        fatalError("Replay cannot acquire focus or post shortcuts")
    }
    static func releasePendingKeys() {}
}
struct Samples: Decodable {
    struct Event: Decodable {
        let kind: String
        let ms: Int
        let delayMs: Int?
        let usages: [UInt32]?
    }
    struct Trace: Decodable {
        let id: String
        let events: [Event]
        let downMs,upMs,practiceMs:[Int]
    }
    let version: Int
    let cases: [Trace]
}
struct Selection: Decodable {
    let id,expected: String
    let direct,interruptBeforeRelease: Bool?
    let secondDownMs,holdMs: Int?
    let order:[Int]?
}
final class Milliseconds { var value=0 }

@main struct Compare {
    static func main() throws {
        let files=CommandLine.arguments.dropFirst().map { URL(fileURLWithPath:$0) }
        for url in files.prefix(2) {
            let suite=try JSONDecoder().decode(Samples.self,from:Data(contentsOf:url))
            precondition(suite.version==1 && !suite.cases.isEmpty)
            var n=0
            for test in suite.cases {
                let t=Milliseconds(), ui=Interaction(now:{ t.value })
                defer { ui.cancel() }
                var seen=[Int](), downs=[Int](), ups=[Int]()
                ui.practicing=true
                ui.onPhysicalPracticePress={ link in precondition(link == .usb); seen.append(t.value) }
                ui.canSend={ fatalError("Practice queried keyboard permission") }
                ui.onResult={ _,_ in fatalError("Practice produced an action") }
                var level=Set<UInt32>(), shutter=Shutter()
                for event in test.events {
                    t.value=event.ms+(event.delayMs ?? 0)
                    if event.kind != "report" {
                        level=[]; shutter=Shutter()
                        ui.reset(.normal,changedDevice:true)
                    } else {
                        let next=Set(event.usages!)
                        for u in Array(next).sorted()+Array(level.subtracting(next)).sorted() {
                            if let down=shutter.edge(page:12,usage:u,pressed:next.contains(u)) {
                                if down { downs.append(event.ms) } else { ups.append(event.ms) }
                                ui.usb(down,at:event.ms)
                            }
                        }
                        level=next
                    }
                }
                if seen != test.practiceMs || downs != test.downMs || ups != test.upMs {
                    print("Mismatch",test.id,seen,test.practiceMs)
                    exit(1)
                }
                n+=seen.count
            }
            print("Swift /",url.lastPathComponent,"/",suite.cases.count,"traces /",n,"pulses")
        }
        let actions=try JSONDecoder().decode([Selection].self,from:Data(contentsOf:files[2]))
        for test in actions {
            var c=Clicks(order:.restored(test.order,upgrading:false))
            c.update(pressed:true,at:0,directDictation:test.direct == true)
            c.update(pressed:false,at:1)
            if let down=test.secondDownMs {
                precondition(c.resolve(at:down)==nil)
                c.update(pressed:true,at:down)
                if test.interruptBeforeRelease == true { c.interrupt(at:down) }
                c.update(pressed:false,at:down+(test.holdMs ?? 1))
            }
            let due=c.deadline ?? 4000
            let name=["none","dictate","send","undo"][c.resolve(at:due)?.rawValue ?? 0]
            precondition(name==test.expected && c.resolve(at:due+1)==nil,test.id)
        }
        print("Swift /",actions.count,"selector cases")
        // What if two 90 ms presses are followed by a long third hold?
        // Exercise on-time and absent timer delivery, with no actions posted.
        var firstAction=0
        for resolved in [true,false] {
            for hold in 700...1000 {
                var c=Clicks()
                c.update(pressed:true,at:0)
                c.update(pressed:false,at:90)
                c.update(pressed:true,at:700)
                c.update(pressed:false,at:790)
                if resolved {
                    precondition(c.resolve(at:918) == .dictate)
                    firstAction+=1
                }
                c.update(pressed:true,at:1400)
                c.update(pressed:false,at:1400+hold)
                precondition(c.resolve(at:c.deadline ?? 4000) == nil)
            }
        }
        // Press before entry must not turn into a Practice pulse. A release
        // delivered late across exit cannot arm the next selection.
        var entry=0,exitCases=0
        for offset in -169...1 {
            let t=Milliseconds(), ui=Interaction(now:{ t.value })
            t.value=7000; ui.practicing=true
            var n=0
            ui.onPhysicalPracticePress={ _ in n+=1 }
            ui.canSend={ fatalError("Practice queried keyboard permission") }
            t.value=7001; ui.usb(true,at:7000+offset)
            t.value=7002; ui.usb(false,at:7001+offset)
            precondition(n==(offset>0 ? 1:0))
            ui.cancel()
            entry+=1
        }
        for queued in [false,true] {
            for delay in 0...168 {
                let t=Milliseconds(), ui=Interaction(now:{ t.value })
                t.value=5000; ui.practicing=true
                var n=0,checks=0
                ui.onPhysicalPracticePress={ _ in n+=1 }
                ui.canSend={ checks+=1;return false }
                t.value=5999
                if !queued { ui.usb(true,at:t.value) }
                t.value=6000; ui.cancel(); ui.practicing=false
                t.value=6001+delay
                if queued { ui.usb(true,at:5999) }
                ui.usb(false,at:6001)
                precondition(n==0 && checks==0 && !ui.isPending)
                t.value=6991; ui.usb(true,at:t.value)
                t.value=6992; ui.usb(false,at:t.value)
                precondition(n==0 && checks==1 && ui.isPending)
                ui.cancel();exitCases+=1
            }
        }
        print("Swift / 602 long-third holds / 0 Send /",firstAction,"earlier Dictate")
        print("Swift /",entry,"entry and",exitCases,"exit boundaries")
    }
}
