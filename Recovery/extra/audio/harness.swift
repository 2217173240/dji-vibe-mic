import Foundation
@main struct Fixture {
    @MainActor static func main() {
        let shouldFail = CommandLine.arguments.contains("fail")
        let once = CommandLine.arguments.contains("once")
        let attempts = OSAllocatedUnfairLock(initialState:0)
        let stop = CommandLine.arguments.contains("stop")
        let delivered = DispatchSemaphore(value:0)
        let writer = AudioWriter {id,stamp,pcm in
            if pcm.isEmpty && shouldFail && (!once || attempts.withLock { x in x += 1; return x == 1 }) { print("simulated HAL flush failure"); return -1 }
            let result = VMDeliver(id, stamp, pcm, pcm.count)
            if !pcm.isEmpty { delivered.signal() }
            return result
        }
        let old = writer.open(77)!
        old([Float](repeating:0.25,count:960), mach_absolute_time())
        precondition(delivered.wait(timeout:.now() + 1) == .success)
        if stop { _ = writer.open(nil) }
        let fresh = writer.open(77)!
        fresh([Float](repeating:-0.25,count:2048), mach_absolute_time())
        guard delivered.wait(timeout:.now() + 1) == .success else { print("new source blocked");return }
        print("Old PCM leak",replay())
    }
}
