import Foundation
import RemoteCore

@main struct Sweep {
    static func main() {
        print("pace,source,tested,expected,accepted,early,missed")
        for pace in Pace.allCases {
            let quiet=pace.rawValue+110
            for kind in ["selector","direct","practice"] {
                var num=0,want=0,allowed=0,fp=0,fn=0
                for extra in [0,1,20,45,100,220] {
                    for st in [0,1,10,25,45,50,110,169,170,183] {
                        for skew in [-1,0,1,5,10,24,25,30,40,44,45,46,49,50,59,60] {
                            for pt in 0...min(110+skew,169) {
                                let c=Milliseconds()
                                c.value=5000
                                let ui=Interaction(now:{c.value})
                                defer { ui.cancel() }
                                var hits=0
                                ui.canSend={ if kind=="practice" { fatalError("Practice access") };return false }
                                ui.onResult={ act,f in precondition(f==nil);hits+=1 }
                                ui.onPhysicalPracticePress={_ in hits+=1}
                                ui.practicing=kind=="practice"
                                if kind=="direct" { ui.directDictation={.toggle} }
                                ui.reset(pace)
                                ui.reset(pace,changedDevice:true)
                                let idle=c.value+extra
                                let stop=quiet/110
                                for j in 0..<stop {
                                    c.value=idle+110*j
                                    ui.receive(.button(pressed:false,milliseconds:110*(j+1)),arrived:c.value,
                                               buttonAt:j==0 ? idle-st : c.value)
                                }
                                c.value=idle+quiet+skew
                                let byte=c.value-pt
                                let eligible = skew>=0 && byte>=5000+quiet && pt<=skew+st
                                ui.receive(.button(pressed:true,milliseconds:110*(stop+1)),arrived:c.value,buttonAt:byte)
                                let accepted=ui.isPending
                                for n in 1...2 {
                                    c.value=idle+quiet+110*n
                                    ui.receive(.button(pressed:false,milliseconds:110*(stop+1+n)),arrived:c.value,buttonAt:c.value)
                                }
                                precondition(hits == ((accepted && kind != "selector") ? 1:0))
                                num+=1
                                if eligible { want+=1 }
                                if accepted { allowed+=1 }
                                if !eligible && accepted { fp+=1 }
                                if eligible && !accepted { fn+=1 }
                            }
                        }
                    }
                }
                print("\(pace),\(kind),\(num),\(want),\(allowed),\(fp),\(fn)")
            }
        }
    }
}
