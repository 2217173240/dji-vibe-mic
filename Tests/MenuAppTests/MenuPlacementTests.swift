import AppKit
import Testing
@testable import MenuApp

@MainActor @Test func detachedMenuUsesCurrentButtonInScreenCoordinates() {
    for screen in [
        CGRect(x: 0, y: 0, width: 1920, height: 1080),
        CGRect(x: 210, y: -956, width: 1470, height: 956),
        CGRect(x: -1600, y: 180, width: 1600, height: 900),
    ] {
        let button = CGRect(x: screen.minX + 900, y: screen.maxY - 30, width: 34, height: 30)
        for delta: CGFloat in [104, -360] {
            var panel = CGRect(x: button.minX + delta, y: button.minY - 152, width: 252, height: 150)
            let origin = MenuPlacement.correction(panel: panel, button: button, screen: screen)
            #expect(origin == CGPoint(x: button.minX, y: panel.minY))
            panel.origin.x = button.minX
            #expect(MenuPlacement.correction(panel: panel, button: button, screen: screen) == nil)
        }
    }
}

@MainActor @Test func menuPreservesSystemPlacementAndIgnoresUnrelatedFrames() {
    let screen = CGRect(x: 210, y: -956, width: 1470, height: 956)
    let button = CGRect(x: 1620, y: -33, width: 34, height: 33)
    var panel = CGRect(x: 1300, y: -185, width: 380, height: 150)
    #expect(MenuPlacement.correction(panel: panel, button: button, screen: screen) == nil)
    panel.origin.x = 900
    #expect(MenuPlacement.correction(panel: panel, button: button, screen: screen)?.x == 1274)
    panel.origin.y -= 100
    #expect(MenuPlacement.correction(panel: panel, button: button, screen: screen) == nil)
    panel.origin.y = 898
    #expect(MenuPlacement.correction(panel: panel, button: button, screen: screen) == nil)
    #expect(MenuPlacement.correction(panel: .zero, button: button, screen: screen) == nil)
}

@MainActor @Test func firstClickAfterChangingDisplaysFollowsTheFinalStatusItem() {
    // Recorded first layouts on two stacked displays. The stale button
    // location preserves its distance from the other display's right edge.
    let external = CGRect(x: 0, y: 0, width: 1920, height: 1080)
    let laptop = CGRect(x: 210, y: -956, width: 1470, height: 956)
    for (screen, button, staleX) in [
        (external, CGRect(x: 1160, y: 1050, width: 46, height: 30), CGFloat(1351)),
        (laptop, CGRect(x: 1111, y: -33, width: 46, height: 33), CGFloat(920)),
    ] {
        // The second case still overlaps the icon by 45 points.
        for width: CGFloat in [236, 300] {
            let panel = CGRect(x: staleX, y: button.minY - 152, width: width, height: 150)
            let origin = MenuPlacement.correction(panel: panel, button: button, screen: screen)
            #expect(origin == CGPoint(x: button.minX, y: panel.minY))
            var aligned = panel
            aligned.origin.x = button.midX - width / 2
            #expect(MenuPlacement.correction(panel: aligned, button: button, screen: screen) == nil)
        }
    }
}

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
            MenuPlacement.Opening(point: point, screen: $0, barHeight: 33)
        }
        #expect(openings.map(\.screen) == [target])
        let click = try #require(openings.first)
        let anchor = click.provisionalButton(width: 37)
        #expect(click.isOnDisplay(anchor))
        #expect(click.isOnDisplay(click.provisionalButton(width: 37.5)))
        #expect(NSMouseInRect(point, anchor, false))
        // Both the previous item and the panel can still be on the old display.
        let old = target == lower ? upper : lower
        let panel = CGRect(x: old.midX, y: old.maxY - 185, width: 236, height: 150)
        #expect(!click.isOnDisplay(CGRect(x: old.midX, y: old.maxY - 33, width: 37, height: 33)))
        let origin = try #require(
            MenuPlacement.correction(panel: panel, button: anchor, screen: target, fromClick: true))
        let moved = CGRect(origin: origin, size: panel.size)
        #expect(target.contains(moved))
        #expect(moved.minX <= point.x && moved.maxX >= point.x)
        #expect(moved.maxY == anchor.minY - 2)
    }
    #expect(MenuPlacement.Opening(point: CGPoint(x: 1400, y: 620), screen: upper, barHeight: 30) == nil)
}

@MainActor @Test func menuRepairsClippedFramesWithoutMovingToAnUnrelatedScreen() {
    let screen = CGRect(x: -1440, y: 0, width: 1440, height: 900)
    let button = CGRect(x: -65, y: 870, width: 33, height: 30)
    var panel = CGRect(x: -100, y: 718, width: 236, height: 150)
    #expect(MenuPlacement.correction(panel: panel, button: button, screen: screen) == CGPoint(x: -268, y: 718))
    // Preserve the inset chosen by AppKit at the right edge.
    let inset = CGRect(x: -244, y: 718, width: 236, height: 150)
    let nearEdge = CGRect(x: -240, y: 870, width: 33, height: 30)
    #expect(MenuPlacement.correction(panel: inset, button: nearEdge, screen: screen) == nil)
    panel.origin.x = 350
    #expect(MenuPlacement.correction(panel: panel, button: button, screen: screen) == nil)
    panel.origin.x = -700
    #expect(MenuPlacement.correction(panel: panel, button: .zero, screen: screen) == nil)
    panel.size.width = screen.width + 1
    #expect(MenuPlacement.correction(panel: panel, button: button, screen: screen) == nil)
}

@MainActor @Test func nearRightEdgeOverlapAloneDoesNotProveAlignment() {
    let screen = CGRect(x: 0, y: 0, width: 1920, height: 1080)
    let button = CGRect(x: 1760, y: 1050, width: 37, height: 30)
    let panel = CGRect(x: 1632, y: 898, width: 236, height: 150)
    let rightAligned = CGPoint(x: button.maxX - panel.width, y: panel.minY)
    #expect(MenuPlacement.correction(panel: panel, button: button, screen: screen, fromClick: true) == rightAligned)
    for x in [rightAligned.x, screen.maxX - panel.width - 6] {
        let native = CGRect(x: x, y: panel.minY, width: panel.width, height: panel.height)
        #expect(MenuPlacement.correction(panel: native, button: button, screen: screen, fromClick: true) == nil)
    }
}

@MainActor private func testPanel(_ level: NSWindow.Level) -> NSPanel {
    let panel = NSPanel(
        contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    panel.level = level
    panel.isReleasedWhenClosed = false
    panel.hidesOnDeactivate = false
    panel.alphaValue = 0
    panel.ignoresMouseEvents = true
    return panel
}

@MainActor @Test func menuTracksLateAppKitGeometryOnlyWhilePresented() throws {
    _ = NSApplication.shared
    let screens = NSScreen.screens.filter { $0.frame.width >= 520 && $0.frame.height >= 200 }
    try #require(!screens.isEmpty)
    let item = testPanel(.statusBar)
    let placeholder = testPanel(.statusBar)
    let menu = testPanel(.popUpMenu)
    let placement = MenuPlacement()
    defer {
        placement.end()
        for window in [item, placeholder, menu] { window.close() }
    }
    item.contentView?.addSubview(NSStatusBarButton(frame: CGRect(x: 0, y: 0, width: 46, height: 22)))
    for display in screens {
        let screen = display.frame
        let x = screen.minX + 80
        let top = screen.maxY - 30
        let stale = CGRect(x: x + 191, y: top - 152, width: 236, height: 150)
        let button = CGRect(x: stale.minX, y: top, width: 46, height: 30)
        item.setFrame(button, display: false)
        placeholder.setFrame(button.offsetBy(dx: -80, dy: 0), display: false)
        menu.setFrame(stale, display: false)
        for window in [placeholder, item, menu] { window.orderBack(nil) }

        placement.begin(at: nil)
        placement.attach(menu)
        #expect(menu.frame == stale)
        // AppKit reports the real position after SwiftUI's initial layout.
        item.setFrameOrigin(CGPoint(x: x, y: top))
        #expect(menu.frame == stale.offsetBy(dx: -191, dy: 0))
        placeholder.setFrameOrigin(CGPoint(x: x + 120, y: top))
        #expect(menu.frame.minX == x)
        // A subsequent SwiftUI move or combined resize/move must not undo it.
        menu.setFrameOrigin(stale.origin)
        #expect(menu.frame.minX == x)
        menu.setFrame(CGRect(x: stale.minX, y: top - 90, width: 248, height: 88), display: false)
        #expect(menu.frame == CGRect(x: x, y: top - 90, width: 248, height: 88))

        placement.end()
        menu.setFrame(stale, display: false)
        #expect(menu.frame == stale)
        // The same view can reopen without another viewDidMoveToWindow.
        placement.begin(at: nil)
        #expect(menu.frame.minX == x)
        placement.attach(nil)
        item.setFrame(button, display: false)
        #expect(menu.frame.minX == x)

        // Opening Settings orders the menu out before onDisappear.
        placement.attach(menu)
        placement.dismiss()
        #expect(!menu.isVisible)
        menu.orderBack(nil)
        item.setFrameOrigin(CGPoint(x: x, y: top))
        #expect(menu.frame.minX == stale.minX)
        placement.attach(nil)
    }
}

@MainActor @Test func clickFollowsItsOwnDisplayEvenWhenBothAppKitFramesAreStale() throws {
    _ = NSApplication.shared
    let screens = NSScreen.screens.map(\.frame).filter { $0.width >= 720 && $0.height >= 300 }
    try #require(!screens.isEmpty)
    let item = testPanel(.statusBar)
    let menu = testPanel(.popUpMenu)
    let placement = MenuPlacement()
    defer {
        placement.end()
        item.close()
        menu.close()
    }
    item.contentView?.addSubview(NSStatusBarButton(frame: CGRect(x: 0, y: 0, width: 37, height: 22)))
    for (index, screen) in screens.enumerated() {
        let previous = screens[(index + 1) % screens.count]
        let button = CGRect(x: screen.minX + 120, y: screen.maxY - 30, width: 37, height: 30)
        let old = CGRect(x: previous.minX + 311, y: previous.maxY - 30, width: 37, height: 30)
        let stale = CGRect(x: old.minX, y: old.minY - 152, width: 236, height: 150)
        for offset: CGFloat in [1, 19, 36] {
            item.setFrame(old, display: false)
            menu.setFrame(stale, display: false)
            item.orderBack(nil)
            menu.orderBack(nil)
            let point = CGPoint(x: button.minX + offset, y: screen.maxY)
            placement.begin(at: point)
            placement.attach(menu)
            #expect(screen.contains(menu.frame))
            #expect(menu.frame.minX <= point.x && menu.frame.maxX >= point.x)
            // A second layout based on the old display must not win.
            menu.setFrame(stale, display: false)
            #expect(screen.contains(menu.frame))
            // AppKit now moves the button, after the cursor has left the bar.
            item.setFrame(button, display: false)
            #expect(menu.frame.minX == button.minX)
            #expect(abs(menu.frame.maxY - button.minY) <= 8)
            menu.setFrame(stale, display: false)
            #expect(menu.frame.minX == button.minX && screen.contains(menu.frame))
            placement.end()
            menu.setFrame(stale, display: false)
            #expect(menu.frame == stale)
        }
    }
}
