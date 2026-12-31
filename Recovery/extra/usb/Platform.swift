import Foundation
nonisolated func uptimeMS() -> Int { fatalError("Only the virtual HID clock may be read") }
enum DeliveryStatus { case window }
enum DictationSession: Equatable {}
struct Focus {
    let stamp: Int
    static func current(since: Int?, blocked: (DeliveryStatus) -> Void) -> Focus? {
        fatalError("No platform focus access during replay")
    }
    static func releasePendingKeys() {}
}
