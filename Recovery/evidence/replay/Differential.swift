import Foundation
struct FixedRNG {
    var x: UInt64 = 0x5064011
    mutating func n(_ bound: Int) -> Int {
        x ^= x << 13; x ^= x >> 7; x ^= x << 17
        return Int(x % UInt64(bound))
    }
}
var random = FixedRNG()
let samples = (0...2).map { v in [report(false, version: v), report(true, version: v)] }
func event(_ e: MainRadio.Signal) -> Radio.Signal {
    switch e {
    case .button(let p, let d): .button(pressed:p, milliseconds:d)
    case .discontinuity(let d): .discontinuity(milliseconds:d)
    }
}
struct Frame: Equatable {
    let number: UInt8
    let pcm: [UInt8]
}
var audioTimes=0
var nbytes=0, callbacks=0, marks=0, maxHeld=0, good=0, faulted=0, interruptions=0, allControls=0, allAudio=0
let trials = Int(CommandLine.arguments[1])!
for run in 0..<trials {
    var stream = [UInt8](), buttons = [Int]()
    let damaged = run % 2 == 1
    let count = 2 + random.n(run % 32 < 4 ? 20 : 7)
    let packetWidth = run % 17 == 0 ? 0 : run/2 % 8 + 1
    let seq = random.n(256)
    let addHeader = run % 5 == 0
    if addHeader { stream.append(0x55) }
    var wire = Data(), frames = [(UInt8,UInt8,Int)]()
    for i in 0..<count {
        let down = random.n(2)
        buttons.append(down)
        stream += samples[(run+i) % 3][down]
    }
    for i in stream.indices {
        let entry = (UInt8(truncatingIfNeeded: seq+i),stream[i],i - (addHeader ? 1 : 0))
        frames.append(entry)
        if random.n(18) == 0 { frames.append((entry.0,entry.1,-1)) }
    }
    var expectedOffsets = [Int](), completedAt = [Int](), audioPos = [Int]()
    var cursor = 0
    while cursor < frames.count {
        let n = min(frames.count-cursor,packetWidth == 0 ? random.n(8)+1 : packetWidth)
        if random.n(11) == 0 { wire.append(contentsOf: [0xaa,0,2,0x55,0x55,0xa5]) }
        let extra = run % 64 == 0 ? 1023 : (random.n(20) == 0 ? random.n(1024) : random.n(12))
        wire.append(contentsOf: [0xaa,UInt8(n*4 + extra/256),UInt8(extra%256)])
        var done = 0
        for f in frames[cursor..<(cursor+n)] {
            if f.2 >= 0 && f.2 % 22 == 12 { expectedOffsets.append(wire.count+11) }
            if f.2 >= 0 && f.2 % 22 == 21 { done+=1 }
            wire.append(contentsOf: [0,0,0,0,0,0,0x55,0,0,0,0x10,f.1,f.0])
            let k = f.2 < 0 ? (f.2 == -1 && audioPos.isEmpty && addHeader ? 0 : max(0,audioPos.count-1)) : f.2 + (addHeader ? 1 : 0)
            if k == audioPos.count { audioPos.append(wire.count) }
            wire.append(contentsOf:[UInt8(k/256),UInt8(k%256)])
            wire.append(Data(repeating:UInt8(random.n(256)),count:109));wire.append(0)
        }
        wire.append(Data(repeating:0x55,count:extra));wire.append(0xa5)
        completedAt.append(contentsOf: repeatElement(wire.count-1,count:done))
        cursor += n
    }
    if damaged {
        switch (run/2) % 6 {
        case 0: wire[expectedOffsets[random.n(count)]] ^= 1
        case 1: wire.removeSubrange((cursor/3)..<(cursor/3+1+random.n(330)))
        case 2: let i = random.n(wire.count); wire.insert(contentsOf:[0xaa,0x23,0xff,0x55],at:i)
        case 3: wire[expectedOffsets[random.n(count)]+1] &+= 2
        case 4: wire.removeLast(1+random.n(1024))
        default: for _ in 0..<20 { wire[random.n(wire.count)] ^= UInt8(random.n(256)) }
        }
        faulted += 1
    }
    let chunk = [1,3,7,64,124,125,126,132,2048,4096,65536][random.n(11)]
    var before = MainRadio(), after = Radio(), pos = 0, tick = random.n(100_000)
    var expect = 0, stamps = [Int](), checked = [Int](), audioStamps = [Int]()
    var oldAudio = [Frame](), newAudio = [Frame](), old = [Radio.Signal](), new = [Radio.Signal]()
    while pos < wire.count {
        if random.n(27) == 0 {
            before.markAudioBoundary(); after.markAudioBoundary(); marks += 1
        }
        let width = run % 100 == 0 ? chunk : (random.n(8) == 0 ? chunk : 1+random.n(950))
        let end = min(pos+width,wire.count)
        let data = wire[pos..<end]
        tick += random.n(25)
        if !damaged {
            while audioStamps.count < audioPos.count, audioPos[audioStamps.count] < end { audioStamps.append(tick) }
            while stamps.count < count, expectedOffsets[stamps.count] < end { stamps.append(tick) }
            while checked.count < count, completedAt[checked.count] < end { checked.append(tick) }
        }
        before.ingest(data, audio:{ oldAudio.append(Frame(number:$0,pcm:Array($1))) }) { old.append(event($0)) }
        after.ingest(data,arrived:tick,hostTime:UInt64(tick)*37+100,audio:{ number, payload, actual in
            if !damaged {
                let k=Int(payload.first!)*256+Int(payload[payload.startIndex+1])
                precondition(Int(actual) == audioStamps[k]*37+100)
                audioTimes+=1
            }
            newAudio.append(Frame(number:number,pcm:Array(payload)))
        }) { ev, stamp in
            new.append(ev)
            if case .button(let p, _) = ev {
                precondition(stamp != nil && stamp! <= tick)
                if !damaged {
                    precondition(expect < count && p == (buttons[expect] == 1))
                    precondition(stamps[expect] == stamp && checked[expect] == tick)
                    good += 1
                }
                expect += 1
            } else { precondition(stamp == nil) }
        }
        precondition(old == new && oldAudio == newAudio && before.bufferedBytes == after.bufferedBytes)
        precondition(after.bufferedBytes <= 2047 && before.interruptions == after.interruptions)
        maxHeld=max(maxHeld,after.bufferedBytes)
        allAudio += newAudio.count;allControls += new.count
        old.removeAll(keepingCapacity:true);new.removeAll(keepingCapacity:true)
        oldAudio.removeAll(keepingCapacity:true);newAudio.removeAll(keepingCapacity:true)
        pos = end;callbacks += 1
    }
    if !damaged { precondition(after.validReports == count && after.bufferedBytes == 0 && expect == count) }
    nbytes += wire.count; interruptions += after.interruptions
}
print("audio timestamp checks",audioTimes)
print("seed 0x5064011 trials",trials,"damaged",faulted,"bytes",nbytes,"callbacks",callbacks)
print("validated timestamps", good, "audio boundaries",marks,"peak buffered bytes",maxHeld)
print("matches against main: audio",allAudio,"controls",allControls,"interruptions",interruptions)
