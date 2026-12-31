import Foundation
import RemoteCore

@main struct Test {
    static func main() {
        print("pace,kind,scenario,shift,firstIdle,pressAt,arrived,cutoff,checks,pulses,actions,valid,breaks")
        for pace in Pace.allCases {
          let quiet=pace.rawValue+Clicks.reportMS
          let guardTicks=quiet/110
          let timing=BeatTiming(pace:pace,bluetoothDelay:550)
          let step=(timing.window(.send).lowerBound+timing.slot/2+550)/110
          for kind in ["selector","direct","practice"] {
            for scenario in ["cold","crc","lateOrigin","paced","later","gap"] {
              let firstIdle=(scenario=="crc" || scenario=="gap") ? 14:0
              let anchor=5000+firstIdle*110+(scenario=="lateOrigin" ? 100:0)
              let barrier=anchor+quiet
              for shift in [-96,-49,-45,-26,-1,0,1,30,44,45,46] {
                let c=Milliseconds()
                c.value=5000
                let ui=Interaction(now:{ c.value })
                defer { ui.cancel() }
                var checks=0,actions=[String](),pulses=[Int]()
                ui.canSend={ checks+=1;return false }
                ui.onResult={ act,f in precondition(f==nil);actions.append(String(describing:act)) }
                ui.onPhysicalPracticePress={_ in pulses.append(c.value)}
                ui.practicing=kind=="practice"
                if kind=="direct" { ui.directDictation={ .toggle } }
                ui.reset(pace)
                ui.reset(pace,changedDevice:true)
                let first=firstIdle+guardTicks
                let bytes=packets((0...(first+step+3)).flatMap { j in
                    var b=report(j==first || (kind=="selector" && j==first+step))
                    if j==13 && scenario=="crc" { b[9] ^= 1 }
                    return b
                },group:1)
                var radio=Radio()
                var pressAt=0,done=0
                func feed(_ from:Int,_ to:Int,_ t:Int) {
                    precondition(t>=c.value)
                    c.value=t
                    radio.ingest(bytes[from..<to],arrived:t) {event,buttonAt in
                        if case .button(true,_)=event,pressAt==0 {
                            pressAt=buttonAt!
                            done=t
                        }
                        ui.receive(event,arrived:t,buttonAt:buttonAt)
                    }
                }
                let w=132*22
                for i in 0..<(bytes.count/w) {
                    let base=i*w
                    let t=anchor+(i-firstIdle)*110
                    if i==first {
                        let cap=t+max(0,shift)
                        let split=base+12*132+3+11+1
                        feed(base,split,t+shift)
                        feed(split,base+w,cap)
                    } else if i==firstIdle && scenario=="paced" {
                        c.value=4900
                        feed(base,base+13*132,t-45)
                        feed(base+13*132,base+w,t)
                    } else if i==13 && scenario=="crc" {
                        feed(base,base+w,t+110)
                    } else if i==13 && scenario=="gap" {
                        feed(base+132,base+w,t+110)
                    } else if i==firstIdle && scenario=="later" {
                        feed(base,base+w,t+1)
                    } else {
                        feed(base,base+w,t)
                    }
                }
                print("\(pace),\(kind),\(scenario),\(shift),\(anchor),\(pressAt),\(done),\(barrier),\(checks),\(pulses.count),\(actions.joined(separator:"-")),\(radio.validReports),\(radio.interruptions)")
              }
            }
          }
        }
    }
}
