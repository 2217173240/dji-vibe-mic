import AppKit
import Testing
@testable import MenuApp

@MainActor @Test func openingUsesTheClickedMenuBarIncludingItsTopEdge() throws {
    let upper = CGRect(x: 0, y: 0, width: 1920, height: 1080)
    let lower = CGRect(x: 210, y: -956, width: 1470, height: 956)
    let left = CGRect(x: -1440, y: 180, width: 1440, height: 900)
    for (point, target) in [
        (CGPoint(x: 1111, y: 0), lower), (CGPoint(x: 1111, y: -1), lower),
        (CGPoint(x: 1111, y: 1080), upper), (CGPoint(x: 0, y: 1080), upper),
        (CGPoint(x: 1919.5, y: 1079.5), upper),
        (CGPoint(x: -0.5, y: 1068), left), (CGPoint(x: -1440, y: 1080), left),
    ] {
        let openings = [upper, lower, left].compactMap {
            MenuPlacement.Click(point: point, screen: $0, barHeight: 33)
        }
        #expect(openings.map(\.screen) == [target])
        let click = try #require(openings.first)
        for width: CGFloat in [37, 37.5, 46] {
            let placement = try #require(click.fallback(width: width))
            #expect(NSMouseInRect(point, placement.button, false))
            let menu = placement.frame(for: CGSize(width: 236, height: 150))
            #expect(target.contains(menu))
            #expect(menu.minX <= point.x && menu.maxX >= point.x)
            #expect(menu.maxY == placement.button.minY - 2)
        }
    }
    #expect(MenuPlacement.Click(point: CGPoint(x: 1400, y: 620), screen: upper, barHeight: 30) == nil)
}

@MainActor @Test func actualCrossScreenClickRejectsBothStalePositions() throws {
    let external = CGRect(x: 0, y: 0, width: 1920, height: 1080)
    let internalScreen = CGRect(x: 210, y: -956, width: 1470, height: 956)
    // A recorded click on the external display. AppKit first moved to the
    // correct display, resized the status item, then moved it 236 pt left.
    let click = try #require(
        MenuPlacement.Click(point: CGPoint(x: 1147, y: 1072), screen: external, barHeight: 31))
    #expect(click.match(CGRect(x: 1111, y: -33, width: 46, height: 33)) == nil)
    #expect(click.match(CGRect(x: 1351, y: 1047, width: 46, height: 33)) == nil)
    #expect(click.match(CGRect(x: 1351, y: 1050, width: 46, height: 30)) == nil)
    let button = CGRect(x: 1115, y: 1050, width: 46, height: 30)
    let placement = try #require(click.match(button))
    #expect(placement.frame(for: CGSize(width: 252, height: 150)) == CGRect(x: 1115, y: 898, width: 252, height: 150))
    let back = try #require(
        MenuPlacement.Click(point: CGPoint(x: 1130, y: 0), screen: internalScreen, barHeight: 34))
    #expect(back.match(button) == nil)
    #expect(back.match(CGRect(x: 875, y: -33, width: 46, height: 33)) == nil)
    #expect(back.match(CGRect(x: 1111, y: -33, width: 46, height: 33)) != nil)
}

@MainActor @Test func menuStaysOnScreenForShortAndWideBindings() throws {
    for screen in [
        CGRect(x: 0, y: 0, width: 1920, height: 1080),
        CGRect(x: 210, y: -956, width: 1470, height: 956),
        CGRect(x: -1440, y: 0, width: 1440, height: 900),
    ] {
        for width: CGFloat in [236, 252, 315.5, 400] {
            for x in [screen.minX, screen.minX + 97.5, screen.maxX - width, screen.maxX - 50] {
                let button = CGRect(x: x, y: screen.maxY - 30, width: 37, height: 30)
                let placement = try #require(MenuPlacement(screen: screen, button: button))
                for height: CGFloat in [88, 150] {
                    let frame = placement.frame(for: CGSize(width: width, height: height))
                    #expect(screen.contains(frame))
                    #expect(frame.minX == button.minX || frame.maxX == button.maxX)
                    #expect(frame.maxY == button.minY - 2)
                    #expect(frame.width >= width && frame.height == height)
                }
            }
        }
        #expect(MenuPlacement(screen: screen, button: .zero) == nil)
        #expect(
            MenuPlacement(screen: screen, button: CGRect(x: screen.minX, y: screen.minY, width: 37, height: 30))
                == nil)
    }
}

@MainActor @Test func aLabelResizeNearTheRightEdgeCannotFlipTheMenu() throws {
    let screen = CGRect(x: 0, y: 0, width: 1920, height: 1080)
    let button = CGRect(x: 1660, y: 1050, width: 37, height: 30)
    let placement = try #require(MenuPlacement(screen: screen, button: button))
    // Actual widths of the two layouts straddle the available 260 points.
    let full = CGSize(width: 252, height: 150)
    let compact = CGSize(width: 263, height: 88)
    for (opening, resized) in [(full, compact), (compact, full)] {
        let first = placement.frame(for: opening)
        let next = placement.frame(for: resized, openingWidth: first.width)
        #expect(screen.contains(next))
        #expect(first.maxY == next.maxY)
        #expect(abs(first.minX - next.minX) <= abs(full.width - compact.width))
        #expect(next.minX <= button.minX && next.maxX >= button.maxX)
        #expect(placement.frame(for: opening, openingWidth: first.width) == first)
    }
}

@MainActor private func statusWindow(_ frame: CGRect) -> NSPanel {
    let panel = NSPanel(
        contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    panel.level = .statusBar
    panel.isReleasedWhenClosed = false
    panel.hidesOnDeactivate = false
    panel.alphaValue = 0
    panel.ignoresMouseEvents = true
    panel.orderBack(nil)
    return panel
}

@MainActor @Test func staleButtonDoesNotOrderAProvisionalMenu() throws {
    _ = NSApplication.shared
    let screens = NSScreen.screens.map(\.frame).filter { $0.width >= 720 && $0.height >= 300 }
    try #require(!screens.isEmpty)
    let domain = "menu.order." + UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName: domain))
    let hub = Hub(defaults: defaults)
    defer { defaults.removePersistentDomain(forName: domain) }
    let item = statusWindow(.zero)
    let placeholder = statusWindow(.zero)
    let locator = MenuLocator { item }
    defer {
        locator.cancel()
        item.close()
        placeholder.close()
    }
    for (index, screen) in screens.enumerated() {
        let previous = screens[(index + 1) % screens.count]
        let button = CGRect(x: screen.minX + 120, y: screen.maxY - 30, width: 37, height: 30)
        let old = CGRect(x: previous.minX + 311, y: previous.maxY - 30, width: 37, height: 30)
        for offset: CGFloat in [1, 19, 36] {
            item.setFrame(old, display: false)
            let point = CGPoint(x: button.minX + offset, y: screen.maxY)
            let click = try #require(MenuPlacement.Click(point: point, screen: screen, barHeight: 31))
            var ordered: [CGRect] = []
            var menu: MenuWindow?
            locator.resolve(click) { placement in
                guard let placement else { Issue.record("Failed to locate status item"); return }
                let window = MenuWindow(placement: placement)
                window.alphaValue = 0
                window.ignoresMouseEvents = true
                window.prepare(hub: hub, open: { _ in })
                // Capture the first order-in itself, before later callbacks can repair it.
                #expect(!window.isVisible)
                let initial = window.frame
                #expect(initial.minX == button.minX && initial.maxY == button.minY - 2)
                #expect(initial.width >= 236 && initial.height == 150)
                window.orderBack(nil)
                #expect(window.frame == initial)
                ordered.append(initial)
                menu = window
            }
            #expect(ordered.isEmpty)
            placeholder.setFrame(button, display: false)
            item.setFrame(button.offsetBy(dx: 236, dy: 0), display: false)
            #expect(ordered.isEmpty)
            item.setFrame(button, display: false)
            let window = try #require(menu)
            #expect(ordered.count == 1)
            item.setFrame(old, display: false)
            item.setFrame(button, display: false)
            #expect(ordered == [window.frame])
            window.close()
        }
    }
}

@MainActor @Test func menuGlassClipsItsCornersBeforeFirstDisplay() throws {
    _ = NSApplication.shared
    let screen = try #require(NSScreen.screens.first).frame
    let button = CGRect(x: screen.minX + 80, y: screen.maxY - 30, width: 37, height: 30)
    let placement = try #require(MenuPlacement(screen: screen, button: button))
    let domain = "menu.corners." + UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName: domain))
    defer { defaults.removePersistentDomain(forName: domain) }
    for compact in [false, true] {
        defaults.set(compact, forKey: "dictationOnly")
        let menu = MenuWindow(placement: placement)
        defer { menu.close() }
        menu.prepare(hub: Hub(defaults: defaults), open: { _ in })
        let glass = try #require(menu.contentView as? NSGlassEffectView)
        let layer = try #require(glass.layer)
        #expect(!menu.isVisible && menu.hasShadow)
        #expect(menu.frame.height == (compact ? 88 : 150))
        #expect(layer.bounds.size == menu.frame.size)
        #expect(glass.cornerRadius > 0)
        #expect(layer.masksToBounds)
        #expect(layer.cornerRadius == glass.cornerRadius)
        #expect(layer.cornerCurve == .continuous)
    }
}

@MainActor @Test func sameDisplayAndKeyboardOpenSynchronously() throws {
    _ = NSApplication.shared
    let screen = try #require(NSScreen.screens.first).frame
    let frame = CGRect(x: screen.minX + 80, y: screen.maxY - 30, width: 37, height: 30)
    let item = statusWindow(frame)
    let locator = MenuLocator { item }
    defer { locator.cancel(); item.close() }
    let click = try #require(
        MenuPlacement.Click(point: CGPoint(x: frame.midX, y: frame.midY), screen: screen, barHeight: 31))
    var anchors: [CGRect] = []
    locator.resolve(click) { if let placement = $0 { anchors.append(placement.button) } }
    locator.resolve(nil) { if let placement = $0 { anchors.append(placement.button) } }
    #expect(anchors == [frame, frame])
}

@MainActor @Test func closingOrReopeningDuringHandoffCancelsPendingOrders() async throws {
    _ = NSApplication.shared
    let screen = try #require(NSScreen.screens.first).frame
    let frame = CGRect(x: screen.minX + 80, y: screen.maxY - 30, width: 37, height: 30)
    let item = statusWindow(frame.offsetBy(dx: 100, dy: 0))
    let locator = MenuLocator { item }
    defer { locator.cancel(); item.close() }
    let click = try #require(
        MenuPlacement.Click(point: CGPoint(x: frame.midX, y: frame.midY), screen: screen, barHeight: 31))
    var shown: [Int] = []
    locator.resolve(click) { _ in shown.append(1) }
    locator.cancel()
    locator.resolve(click) { _ in shown.append(2) }
    locator.resolve(click) { _ in shown.append(3) }
    try await Task.sleep(for: .milliseconds(26))
    #expect(shown.isEmpty)
    item.setFrame(frame, display: false)
    #expect(shown == [3])
    try await Task.sleep(for: .milliseconds(115))
    #expect(shown == [3])
}

@MainActor @Test func missingReplicaUsesClickOnlyOnceAndNeverJumps() async throws {
    let screen = CGRect(x: 210, y: -956, width: 1470, height: 956)
    let point = CGPoint(x: 1470, y: 0)
    let click = try #require(MenuPlacement.Click(point: point, screen: screen, barHeight: 34))
    let locator = MenuLocator { nil }
    var anchors: [MenuPlacement] = []
    locator.resolve(click) { if let placement = $0 { anchors.append(placement) } }
    #expect(anchors.isEmpty)
    try await Task.sleep(for: .milliseconds(160))
    let anchor = try #require(anchors.first)
    #expect(NSMouseInRect(point, anchor.button, false))
    #expect(anchor.screen == screen)
    #expect(anchors.count == 1)
    locator.cancel()
}
