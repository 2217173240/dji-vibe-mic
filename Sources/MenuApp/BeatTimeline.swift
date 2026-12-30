import Foundation
import RemoteCore

/// Projection only. The timeline never sends an action.
struct Beat: Equatable {
    let start: Int
    let timing: BeatTiming
    let armed: Bool
    let selection: TapAction?
    // Leave the panel neutral while the final Bluetooth report is in flight.
    // The highlight and fill windows themselves must not move.
    var end: Int { start + timing.duration + timing.confirmationDelay }

    func active(at time: Int) -> TapAction? {
        selection ?? (armed ? timing.action(at: time - start) : nil)
    }

    // Progress is local to the currently selectable slot. A missed frame
    // never extends the window or carries progress into the next action.
    func progress(for action: TapAction, at time: Int) -> CGFloat {
        if let selection { return selection == action ? 1 : 0 }
        let window = timing.window(action)
        let elapsed = time - start
        guard armed, window.contains(elapsed) else { return 0 }
        return CGFloat(elapsed - window.lowerBound) / CGFloat(window.count - 1)
    }
}
