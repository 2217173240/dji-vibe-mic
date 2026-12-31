import Foundation
import LC3
import MicAudio

private let fs = Int(VM_RATE), nf = Int(VM_SAMPLES), nbytes = Int(VM_BYTES)
private let ft = Int32(VM_FRAME_US), sr = Int32(VM_RATE)

private final class Stream {
    private let memory: UnsafeMutableRawPointer
    let encoder: lc3_encoder_t
    let direct: OpaquePointer
    let voice: VoiceDecoder
    init() {
        memory = .allocate(byteCount: Int(lc3_encoder_size(ft, sr)), alignment: 16)
        encoder = lc3_setup_encoder(ft,sr,0,memory)!
        direct = VMCodecCreate()!
        voice = VoiceDecoder()!
    }
    deinit { memory.deallocate(); VMCodecDestroy(direct) }
    func encode(_ x: [Float]) -> [UInt8] {
        precondition(x.count == nf)
        var bytes = [UInt8](repeating:0,count:nbytes)
        precondition(lc3_encode(encoder,LC3_PCM_FORMAT_FLOAT,x,1,Int32(nbytes),&bytes)==0)
        return bytes
    }
    func play(_ payload:[UInt8], _ seq:Int, _ output: inout [Float]) {
        voice.decode(sequence: UInt8(truncatingIfNeeded:seq), payload:payload[...], into:&output)
    }
}

private func db(_ ratio:Double)->Double { 20*log10(max(ratio,1e-15)) }
private func row(_ values:[Double])->String {
    values.map { $0.isFinite ? String(format:"%.10g", $0) : "" }.joined(separator:",") + "\n"
}
private func tone(_ hz:Int, _ amplitude:Double, _ frame:Int)->[Float] {
    let w = (Double(hz)*2 * .pi) / Double(fs)
    return (0..<nf).map { Float(amplitude * sin(w*Double(frame*nf + $0))) }
}
private func characterize(_ x:ArraySlice<Float>, hz:Int, amp:Double)->[Double] {
    precondition(x.count == fs)
    let w = (Double(hz)*2 * .pi) / Double(fs)
    var energy=0.0, s=0.0, c=0.0, peak=0.0
    for (i,v) in x.enumerated() {
        precondition(v.isFinite)
        let a = Double(v)
        s += a * sin(w*Double(i)); c += a * cos(w*Double(i))
        energy += a*a; peak = max(peak, abs(a))
    }
    let n=Double(x.count)
    let fundamental = 2*hypot(s,c)/n
    let residual = sqrt(max(0,energy/n - 0.5*fundamental*fundamental))
    // At a rejected tone, a normalized residual divided by noise is meaningless.
    let ratio = fundamental > amp*1e-3 ? db(residual*sqrt(2)/fundamental) : .nan
    return [peak, sqrt(energy/n), fundamental, db(fundamental/amp), residual, ratio]
}

@main struct Measure {
    static func main() throws {
        if CommandLine.arguments.count == 3 {
            let data = try Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1]))
            let clipSize=96000
            precondition(data.count % (clipSize * 4) == 0)
            let input=data.withUnsafeBytes { Array($0.bindMemory(to:Float.self)) }
            var combined=Data()
            for origin in stride(from:0,to:input.count,by:clipSize) {
                let stream=Stream()
                var raw=[Float](),soft=[Float](), block=[Float](repeating:0,count:nf)
                for i in 0..<(clipSize / nf) {
                    let offset=origin+i*nf
                    let payload=stream.encode(Array(input[offset..<(offset+nf)]))
                    precondition(VMDecode(stream.direct,payload,&block) == 0)
                    raw.append(contentsOf:block)
                    stream.play(payload,i,&soft)
                }
                precondition(raw.count == clipSize && soft.count == clipSize && stream.voice.concealed==0)
                raw.withUnsafeBytes { combined.append(contentsOf:$0) }
                soft.withUnsafeBytes { combined.append(contentsOf:$0) }
            }
            try combined.write(to:URL(fileURLWithPath:CommandLine.arguments[2]))
            return
        }
        let out=URL(fileURLWithPath:CommandLine.arguments[1])
        let delay=Int(lc3_delay_samples(ft,sr))
        precondition(fs==48000 && nf==240 && nbytes==111 && delay==120)
        var table="frequency_hz,amplitude,raw_peak,raw_rms,raw_fundamental,raw_gain_db,raw_residual_rms,raw_residual_dbc,app_peak,app_rms,app_fundamental,app_gain_db,app_residual_rms,app_residual_dbc,softened_samples,transfer_max_abs_error\n"
        let tones = [20,40,50,80,100,125,200,250,500,1000,2000,3000,4000,5000,6000,7500,8000,9000,10000,11000,12000,13000,14000,15000,16000,17000,18000,18500,19000,19500,19900,20000,20500,21000,22000,23000]
        let amps=[0.001,0.01,0.08,0.2,0.35,0.375,0.4,0.5,0.7,0.95]
        let frames=20 + fs/nf
        var n=0
        for freq in tones {
            for amp in amps {
                let stream=Stream()
                var raw=[Float](),soft=[Float](), block=[Float](repeating:0,count:nf)
                for f in 0..<frames {
                    let bytes = stream.encode(tone(freq,amp,f))
                    precondition(VMDecode(stream.direct, bytes, &block)==0)
                    raw.append(contentsOf:block)
                    stream.play(bytes,f,&soft)
                }
                precondition(stream.voice.concealed==0 && raw.count==soft.count)
                let real=raw.suffix(fs), result=soft.suffix(fs)
                var touched=0, maxError=0.0
                for (x,y) in zip(real,result) {
                    let ax=abs(Double(x))
                    if ax > 0.375 { touched+=1 }
                    let mag=(ax <= 0.375 ? 2*ax : 1 - 1/(32*ax-8))
                    let predicted=x<0 ? -mag:mag
                    maxError=max(maxError,abs(predicted-Double(y)))
                }
                precondition(maxError < 1e-6)
                let a=characterize(real,hz:freq,amp:amp)
                let b=characterize(result,hz:freq,amp:amp)
                table += row([Double(freq),amp] + a + b + [Double(touched),maxError])
                n+=1
            }
        }
        try table.write(to:out.appendingPathComponent("tones.csv"),atomically:true,encoding:.utf8)
        print("Tone/level pairs",n,"sample comparisons",n*fs)
        // An independent, nonperiodic stimulus makes the delay unambiguous.
        let probe=Stream()
        var state=UInt64(0x401121), x=[Float](), y=[Float]()
        for i in 0..<300 {
            var frame=[Float]()
            for _ in 0..<nf {
                state = state &* 6364136223846793005 &+ 1442695040888963407
                frame.append((Float(state>>40)/Float(1<<24) - 0.5)*0.20)
            }
            x.append(contentsOf:frame)
            let bytes=probe.encode(frame)
            probe.play(bytes,i,&y)
        }
        var score="lag_samples,normalized_correlation\n"
        var best = -1.0, lagBest = -1
        for lag in 0...480 {
            var xx=0.0, yy=0.0, xy=0.0
            for i in (nf*20)..<(x.count-480) {
                let a=Double(x[i]), b=Double(y[i+lag])
                xx+=a*a; yy+=b*b; xy+=a*b
            }
            let r=xy/sqrt(xx*yy)
            score += row([Double(lag),r])
            if r>best {best=r;lagBest=lag}
        }
        try score.write(to:out.appendingPathComponent("delay.csv"),atomically:true,encoding:.utf8)
        print("Best lag",lagBest,"correlation",best,"library delay",delay)
        precondition(lagBest==delay)
        var loss="first_sequence,lost,delta_mod_256,kept_input_frames,decoded,plc_frames,output_samples,net_loss_ms,app_peak\n"
        for start in [0,204,205,251] {
            for skip in Array(0...16)+[32,64,127,254,255,256,257] {
                let stream=Stream()
                var pcm=[Float](), count=0
                for i in 0..<(100+skip) {
                    let payload = stream.encode(tone(1000,0.08,i))
                    if (50..<(50+skip)).contains(i) { continue }
                    stream.play(payload,start+i,&pcm)
                    count+=1
                }
                let stride=(skip+1)%256
                let plc = (1...5).contains(stride) ? stride-1 : 0
                let decoded=count - (stride==0 ? 1:0)
                precondition(pcm.allSatisfy { $0.isFinite && abs($0)<=1.0 })
                precondition(stream.voice.concealed==plc && stream.voice.decoded==decoded)
                precondition(pcm.count==(decoded+plc)*nf)
                let ms=Double((100+skip)*nf-pcm.count)*1000/Double(fs)
                let peak=Double(pcm.map { abs($0) }.max()!)
                loss += row([Double(start),Double(skip),Double(stride),Double(count),Double(decoded),Double(plc),Double(pcm.count),ms,peak])
            }
        }
        try loss.write(to:out.appendingPathComponent("loss.csv"),atomically:true,encoding:.utf8)
        print("Loss cases",loss.split(separator:"\n").count-1)
    }
}
