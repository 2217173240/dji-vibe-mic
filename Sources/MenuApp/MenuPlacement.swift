import AppKit

/// MenuBarExtra can open using the previous display's distance from the
/// right edge. AppKit then moves the status button, sometimes *after* the
/// panel's first layout. Follow the real button for this presentation only.
final class MenuPlacement: NSObject {
    /// The cursor identifies the display. A menu-bar replica can still be
    /// reporting the other display's button and panel frames at this point.
    struct Opening {
        let point: CGPoint
        let screen: CGRect
        let barHeight: CGFloat

        init?(point: CGPoint, screen: CGRect, barHeight: CGFloat) {
            // In AppKit a top edge belongs to the display below the edge.
            // CGRect.contains uses the opposite vertical convention.
            guard NSMouseInRect(point, screen, false), barHeight > 0,
                screen.maxY - point.y < barHeight
            else { return nil }
            self.point = point
            self.screen = screen
            self.barHeight = barHeight
        }

        func isOnDisplay(_ frame: CGRect) -> Bool {
            !frame.isEmpty && screen.contains(frame) && abs(frame.maxY - screen.maxY) <= 2
        }

        func provisionalButton(width: CGFloat) -> CGRect {
            let width = min(screen.width, max(1, width))
            let x = min(max(screen.minX, (point.x - width / 2).rounded()), screen.maxX - width)
            return CGRect(x: x, y: screen.maxY - barHeight, width: width, height: barHeight)
        }
    }

    private(set) weak var window: NSWindow?
    private weak var confirmedButton: NSWindow?
    private var opening: Opening?
    private var presented = false
    private var positioning = false

    func begin() {
        // MenuBarAgent may synthesize an event at the item's old center.
        // Sample once, before refreshing the hub. Never track mouse movement.
        let type = NSApp.currentEvent?.type
        begin(at: type == .keyDown || type == .keyUp ? nil : NSEvent.mouseLocation)
    }

    func begin(at point: CGPoint?) {
        guard !presented else { return }
        presented = true
        if let point, let display = NSScreen.screens.first(where: { NSMouseInRect(point, $0.frame, false) }) {
            let height = max(
                display.safeAreaInsets.top, NSStatusBar.system.thickness,
                display.frame.maxY - display.visibleFrame.maxY)
            opening = Opening(point: point, screen: display.frame, barHeight: height)
        }
        observe()
    }

    func end() {
        presented = false
        opening = nil
        confirmedButton = nil
        NotificationCenter.default.removeObserver(self)
    }

    func dismiss() {
        // orderOut can hide the window before SwiftUI calls onDisappear.
        end()
        window?.orderOut(nil)
    }

    // The first presentation can precede viewDidMoveToWindow. Subsequent
    // presentations can reuse the same window without reattaching the view.
    func attach(_ window: NSWindow?) {
        self.window = window
        observe()
    }

    private func observe() {
        let center = NotificationCenter.default
        center.removeObserver(self)
        guard presented, window != nil else { return }
        // Observe only while presented. The active status window may not
        // exist yet, or may be replaced when moving between displays.
        for event in [
            NSWindow.didMoveNotification, NSWindow.didResizeNotification,
            NSWindow.didChangeScreenNotification, NSWindow.didBecomeKeyNotification,
            NSWindow.didChangeOcclusionStateNotification,
        ] {
            center.addObserver(self, selector: #selector(changed), name: event, object: nil)
        }
        center.addObserver(
            self, selector: #selector(displaysChanged),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
        align()
    }

    @objc private func displaysChanged() {
        // Coordinates from before a display disconnect or rearrangement expire.
        opening = nil
        confirmedButton = nil
        align()
    }

    @objc private func changed(_ notification: Notification) {
        guard let source = notification.object as? NSWindow,
            source === window || source.level == .statusBar
        else { return }
        align()
    }

    private func align() {
        guard presented, !positioning, let window, !window.frame.isEmpty else { return }
        let items = Self.statusWindows()
        let panel = window.frame
        let origin: CGPoint?
        if let opening {
            let item = items.first {
                opening.isOnDisplay($0.frame)
                    && ($0 === confirmedButton || NSMouseInRect(opening.point, $0.frame, false))
            }
            if let item { confirmedButton = item }
            // Never transfer a stale x coordinate or right margin between
            // displays. Use only the button width until AppKit catches up.
            let button =
                item?.frame
                ?? opening.provisionalButton(width: items.first?.frame.width ?? NSStatusBar.system.thickness)
            origin = Self.correction(panel: panel, button: button, screen: opening.screen, fromClick: true)
        } else {
            // No pointer anchor (e.g. keyboard navigation). Respect AppKit's
            // choice of display, without guessing from keyboard focus.
            guard window.isVisible, let item = items.first(where: { $0.screen?.frame.intersects(panel) == true }),
                let display = item.screen
            else { return }
            origin = Self.correction(panel: panel, button: item.frame, screen: display.frame)
        }
        guard let origin, origin != panel.origin else { return }
        positioning = true
        defer { positioning = false }
        window.setFrameOrigin(origin)
    }

    private static func statusWindows() -> [NSWindow] {
        // Other displays can have placeholder windows at the same level.
        // Only the app's actual status button is an anchor.
        func containsButton(_ view: NSView) -> Bool {
            view is NSStatusBarButton || view.subviews.contains(where: containsButton)
        }
        return NSApp.windows.filter {
            $0.level == .statusBar && $0.isVisible && !$0.frame.isEmpty
                && $0.contentView.map(containsButton) == true
        }
    }

    static func correction(panel: CGRect, button: CGRect, screen: CGRect, fromClick: Bool = false) -> CGPoint? {
        guard !panel.isEmpty, !button.isEmpty, screen.contains(button), panel.width <= screen.width,
            abs(button.maxY - screen.maxY) <= 2, panel.height + 2 <= button.minY - screen.minY
        else { return nil }
        let below = screen.intersects(panel) && panel.minY >= screen.minY && abs(panel.maxY - button.minY) <= 8
        guard fromClick || below else { return nil }

        // Overlap alone is not alignment, even for menus opening to the
        // left. Keep native leading, trailing, centered and edge placements.
        let fits = button.minX + panel.width <= screen.maxX
        let x = fits ? button.minX : max(screen.minX, button.maxX - panel.width)
        let centered = abs(panel.midX - button.midX) <= 1
        let clamped = screen.maxX - panel.maxX <= 8 && panel.minX <= button.midX && panel.maxX >= button.midX
        if below && screen.contains(panel) && (centered || clamped || abs(panel.minX - x) < 1) {
            return nil
        }
        let y = below ? panel.minY : button.minY - panel.height - 2
        return CGPoint(x: x, y: y)
    }
}
