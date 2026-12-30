import AppKit

/// A presentation has exactly one anchor. AppKit can report a status-item
/// frame on the old display, or at the old right margin on the new display.
struct MenuPlacement: Equatable {
    let screen: CGRect
    let button: CGRect

    init?(screen: CGRect, button: CGRect) {
        guard !button.isEmpty, screen.contains(button), abs(screen.maxY - button.maxY) <= 2 else { return nil }
        self.screen = screen
        self.button = button
    }

    func frame(for size: CGSize, openingWidth: CGFloat? = nil) -> CGRect {
        let width = min(ceil(size.width), screen.width)
        let height = min(ceil(size.height), button.minY - screen.minY)
        // Choose a side once. A slightly wider status label near the right
        // edge should move only enough to fit, never flip the entire menu.
        let fitsRight = button.minX + (openingWidth ?? width) <= screen.maxX
        let x = fitsRight ? min(button.minX, screen.maxX - width) : max(screen.minX, button.maxX - width)
        return CGRect(x: x, y: max(screen.minY, button.minY - height - 2), width: width, height: height)
    }

    struct Click {
        let point: CGPoint
        let screen: CGRect
        let barHeight: CGFloat

        init?(point: CGPoint, screen: CGRect, barHeight: CGFloat) {
            // AppKit's unflipped coordinates include the top edge. This matters
            // when one display starts exactly at the bottom of another.
            guard NSMouseInRect(point, screen, false), barHeight > 0, barHeight < screen.height,
                screen.maxY - point.y < barHeight
            else { return nil }
            self.point = point
            self.screen = screen
            self.barHeight = barHeight
        }

        init?(at point: CGPoint) {
            guard let display = NSScreen.screens.first(where: { NSMouseInRect(point, $0.frame, false) }) else {
                return nil
            }
            let height = max(
                display.safeAreaInsets.top, NSStatusBar.system.thickness,
                display.frame.maxY - display.visibleFrame.maxY)
            self.init(point: point, screen: display.frame, barHeight: height)
        }

        func match(_ frame: CGRect) -> MenuPlacement? {
            guard NSMouseInRect(point, frame, false) else { return nil }
            return MenuPlacement(screen: screen, button: frame)
        }

        // If the OS never supplies a matching replica, stay under this click.
        // This is a final anchor, never a provisional frame to move on screen.
        func fallback(width: CGFloat) -> MenuPlacement? {
            let width = min(screen.width, max(1, width))
            let x = min(max(screen.minX, (point.x - width / 2).rounded()), screen.maxX - width)
            let rect = CGRect(x: x, y: screen.maxY - barHeight, width: width, height: barHeight)
            return MenuPlacement(screen: screen, button: rect)
        }
    }
}

/// No window is ordered while waiting for the *clicked* status button. Observe
/// only during an unresolved opening, never after the first visible frame.
final class MenuLocator: NSObject {
    private let buttonWindow: () -> NSWindow?
    private var pending: MenuPlacement.Click?
    private var completion: ((MenuPlacement?) -> Void)?
    private var deadline: Task<Void, Never>?

    init(buttonWindow: @escaping () -> NSWindow?) {
        self.buttonWindow = buttonWindow
    }

    func resolve(_ click: MenuPlacement.Click?, show: @escaping (MenuPlacement?) -> Void) {
        cancel()
        guard let click else {
            // Keyboard navigation has no pointing location.
            guard let button = buttonWindow(), let screen = button.screen else { return show(nil) }
            return show(MenuPlacement(screen: screen.frame, button: button.frame))
        }
        if let frame = buttonWindow()?.frame, let placement = click.match(frame) { return show(placement) }
        pending = click
        completion = show
        for name in [
            NSWindow.didMoveNotification, NSWindow.didResizeNotification, NSWindow.didChangeScreenNotification,
            NSWindow.didChangeOcclusionStateNotification,
        ] {
            NotificationCenter.default.addObserver(self, selector: #selector(changed), name: name, object: nil)
        }
        deadline = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(90))
            // A second opening can cancel this one after sleep has returned
            // but before the main actor resumes the task.
            guard !Task.isCancelled else { return }
            self?.finishWaiting()
        }
    }

    @objc private func changed(_ notification: Notification) {
        guard let item = buttonWindow(), notification.object as? NSWindow === item,
            let placement = pending?.match(item.frame)
        else { return }
        finish(placement)
    }

    private func finishWaiting() {
        guard let pending else { return }
        let frame = buttonWindow()?.frame ?? .zero
        let width = frame.width > 0 ? frame.width : NSStatusBar.system.thickness
        finish(pending.match(frame) ?? pending.fallback(width: width))
    }

    private func finish(_ placement: MenuPlacement?) {
        let show = completion
        cancel()
        show?(placement)
    }

    func cancel() {
        NotificationCenter.default.removeObserver(self)
        pending = nil
        completion = nil
        deadline?.cancel()
        deadline = nil
    }
}
