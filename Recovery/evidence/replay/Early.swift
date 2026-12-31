import RemoteCore
import Foundation
@main struct Early {
    static func main() {
        print("pace,order,delay,beat,position,device,valid,observed,expected,action,calls")
        for pace in Pace.allCases {
            for order in BeatOrder.choices {
                for d in [0, 5, 25, 40, 44, 45, 55, 550] {
                    let timing=BeatTiming(pace:pace,bluetoothDelay:d,order:order)
                    for i in 0..<3 {
                        let beat=order.actions[i]
                        let boundary=timing.window(beat).lowerBound
                        let n=(boundary+d+109)/110
                        let bytes=packets((0...(n+4)).flatMap { j in
                            report(j==1 || j==n+1)
                        },group:1)
                        let size=132*22
                        for offset in [-45,-20,-5,-1,0,1,5,20] {
                            let c=Milliseconds()
                            c.value=4700
                            let ui=Interaction(now:{c.value})
                            defer { ui.cancel() }
                            var result=[TapAction](), checked=0
                            ui.setOrder(order);ui.setBluetoothDelay(d);ui.reset(pace)
                            ui.practicing=true
                            ui.canSend={ fatalError() }
                            ui.onResult={ a,f in precondition(f==nil);result.append(a) }
                            let target=boundary+offset
                            let arrival=max(target+45,boundary+d)
                            if arrival-target>=170 { continue }
                            var radio=Radio()
                            var lastTime=4700
                            func chunk(_ base:Int,_ end:Int,_ stamp:Int) {
                                precondition(stamp>=lastTime)
                                c.value=stamp;lastTime=stamp
                                radio.ingest(bytes[base..<end],arrived:stamp) { e,bt in
                                    if case .button(true,_)=e { checked+=1 }
                                    ui.receive(e, arrived:stamp,buttonAt:bt)
                                }
                            }
                            for j in 0..<(bytes.count/size) {
                                let b=j*size,t=5000+(j-1)*110
                                if j==n+1 {
                                    let split=b+12*132+15
                                    chunk(b,split,5000+target)
                                    chunk(split,b+size,5000+arrival)
                                } else {
                                    let time=j<n+1 ? min(5000+target,t):max(5000+arrival,t)
                                    chunk(b,b+size,time)
                                }
                            }
                            precondition(checked==2 && radio.interruptions==0 && radio.validReports==n+5)
                            print("\(pace),\(order.stored.map(String.init).joined()),\(d),\(beat),\(i),\(n*110),\(arrival),\(target),\(offset>=0 ? String(describing:beat) : "nil"),\(result.first.map {String(describing:$0)} ?? "nil"),\(result.count)")
                        }
                    }
                }
            }
        }
    }
}
