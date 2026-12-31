import Foundation
let VM_MAX_SAMPLES = 3840
nonisolated func mach_absolute_time() -> UInt64 { DispatchTime.now().uptimeNanoseconds }
nonisolated func uptimeMS() -> Int { Int(mach_absolute_time() / 1000000) }
nonisolated func AudioConvertHostTimeToNanos(_ host: UInt64) -> UInt64 { host }
nonisolated func VMDeliver(_ device: UInt32, _ stamp: UInt64, _ samples: [Float], _ count: Int) -> Int32 { testDeliver(device, stamp, samples, count, mach_absolute_time()) }
nonisolated final class OSAllocatedUnfairLock<Value>: @unchecked Sendable {
    private let lock = NSLock()
    private var value: Value
    init(initialState: Value) { value = initialState }
    func withLock<T>(_ block: (inout Value) -> T) -> T { lock.lock(); defer {lock.unlock()}; return block(&value) }
}
