import AppKit
import SwiftUI
import RemoteCore
import Testing
@testable import MenuApp

@MainActor @Test func beatUsesDeviceEdgesAndCannotCommitAnAction() {
    var now = 4_000
    let input = Interaction(now: { now })
    var current: Beat?
    var changes = 0
    input.onBeat = { current = $0; changes += 1 }
    var results = [TapAction]()
    input.onResult = { action, _ in results.append(action) }

    func report(_ index: Int, _ down: Bool, jitter: Int = 0) {
        now = 4_000 + index * 110 + jitter
        input.receive(.button(pressed: down, milliseconds: 800_000 + index * 110), arrived: now)
    }
    report(0, false)
    report(1, true)
    #expect(current?.armed == false)
    for tick in 2...12 { report(tick, false) }
    #expect(changes == 2)
    #expect(current?.start == 4110)
    #expect(current?.active(at: 4659) == nil)
    #expect(current?.active(at: 4660) == .dictate)
    report(13, true, jitter: 23)
    #expect(current?.selection == .dictate)
    #expect(current?.active(at: 6200) == .dictate)
    #expect(results.isEmpty)
    report(14, false)
    report(15, false)
    #expect(current == nil && results == [.dictate])
    for tick in 16...65 { report(tick, tick == 21) }
    #expect(current == nil && results == [.dictate])
    #expect(!input.isPending)
}

@MainActor @Test func clocksMustAgreeBeforeConfirmingSend() {
    for jitter in [-110, 0, 60] {
        final class Clock { var value = 0 }
        let clock = Clock()
        let input = Interaction(now: { clock.value })
        var actions: [TapAction] = []
        input.onResult = { action, _ in actions.append(action) }
        for tick in 0...40 {
            clock.value = 5000 + tick * 110 + (tick == 21 ? jitter : 0)
            input.receive(.button(pressed: tick == 1 || tick == 21, milliseconds: 1000 + tick * 110), arrived: clock.value)
        }
        #expect(actions == (jitter < 0 ? [] : [.send]))
    }
}

@MainActor @Test func displayAndSelectorShareEveryBoundary() {
    for pace in Pace.allCases {
        let beat = Beat(start: 4000, timing: BeatTiming(pace: pace), armed: true, selection: nil)
        for t in 0...pace.duration {
            #expect(beat.active(at: 4000 + t) == pace.action(at: t))
            for action in BeatOrder.standard.actions {
                let window = pace.window(action)
                let fraction = beat.progress(for: action, at: 4000 + t)
                if !window.contains(t) || t == window.lowerBound {
                    #expect(fraction == 0)
                } else {
                    #expect(fraction > beat.progress(for: action, at: 3999 + t))
                    #expect(fraction <= 1)
                    if t == window.upperBound - 1 { #expect(fraction == 1) }
                }
            }
        }
    }
}

@MainActor @Test func heldWakeAndConfirmedChoiceNeverSweepToAnotherAction() {
    let wake = Beat(start: 0, timing: BeatTiming(pace: .normal), armed: false, selection: nil)
    let locked = Beat(start: 0, timing: BeatTiming(pace: .normal), armed: true, selection: .undo)
    for time in [0, 550, 800, 1150, 1450, 2100, 2500] {
        for action in BeatOrder.standard.actions {
            #expect(wake.progress(for: action, at: time) == 0)
            #expect(locked.progress(for: action, at: time) == (action == .undo ? 1 : 0))
        }
    }
}

@MainActor @Test func beatSettingsAndPracticeEnd() {
    let domain = "beat." + UUID().uuidString
    let defaults = UserDefaults(suiteName: domain)!
    defer { defaults.removePersistentDomain(forName: domain) }
    let hub = Hub(defaults: defaults)
    hub.prepareControls()
    hub.section = .practice
    var visible: Beat?
    hub.displayBeat = { visible = $0 }
    hub.tap()
    #expect(visible?.armed == true && visible?.selection == nil)
    hub.section = .shortcuts
    #expect(visible == nil)
    hub.section = .practice
    hub.tap()
    hub.pace = .fast
    #expect(visible == nil)
    hub.section = .shortcuts
}

@MainActor @Test func beatAlignmentUsesTheVisibleScreenAndIgnoresAmbiguousWindows() {
    for screen in [CGRect(x: 0, y: 0, width: 1470, height: 956),
                   CGRect(x: -1600, y: 956, width: 1600, height: 900),
                   CGRect(x: 200, y: -900, width: 1600, height: 900)] {
        let visible = CGRect(x: screen.minX + 48, y: screen.minY + 40,
                             width: screen.width - 48, height: screen.height - 72)
        let y = visible.minY + 24
        let capsule = CGRect(x: visible.midX - 36, y: 956 - y - 30, width: 72, height: 30)
        let container = CGRect(x: visible.midX - 360, y: 956 - y - 180, width: 720, height: 180)
        func origin(_ windows: [CGRect]) -> CGPoint {
            BeatPlacement.origin(visible: visible, screen: screen, top: 956, windows: windows)
        }
        let aligned = CGPoint(x: capsule.maxX + 8, y: y)
        #expect(origin([container]) == aligned)
        #expect(origin([capsule]) == aligned)
        #expect(origin([container, capsule]) == origin([]))
        #expect(origin([capsule.offsetBy(dx: 140, dy: 0)]) == origin([]))
        #expect(origin([]) == CGPoint(x: visible.midX + 44, y: visible.minY + 16))
    }
}

@MainActor @Test func hiddenSelectorOrLateMainQueueCanNeverConfirmSend() {
    for visible in [true, false] {
        final class Clock { var value = 0 }
        let clock = Clock()
        let input = Interaction(now: { clock.value })
        input.selectorVisible = { visible }
        var actions: [TapAction] = []
        input.onResult = { action, _ in actions.append(action) }
        for tick in 0...42 {
            let arrived = 5000 + tick * 110
            clock.value = arrived + (visible && tick == 36 ? 120 : 0)
            input.receive(.button(pressed: tick == 1 || tick == 36, milliseconds: 12000 + tick * 110), arrived: arrived)
        }
        #expect(actions.isEmpty && !input.isPending)
    }
}

@MainActor @Test func usbConfirmsOnlyTheSelectedActionAfterRelease() async throws {
    for action in BeatOrder.standard.actions {
        final class Clock { var value = 5_000 }
        let clock = Clock()
        let input = Interaction(now: { clock.value })
        var actions: [TapAction] = []
        input.onResult = { action, focus in
            #expect(focus == nil)
            actions.append(action)
        }
        input.usb(true, at: clock.value)
        clock.value += 60
        input.usb(false, at: clock.value)
        clock.value = 5_000 + Pace.normal.window(action).lowerBound + 200
        input.usb(true, at: clock.value)
        #expect(actions.isEmpty)
        clock.value += 60
        input.usb(false, at: clock.value)
        clock.value += 128
        try await Task.sleep(for: .milliseconds(200))
        #expect(actions == [action])
    }
}

@MainActor @Test func highlightColorPersistsIncludingBlackAndKeepsSymbolsLegible() {
    let name = "tint." + UUID().uuidString
    let defaults = UserDefaults(suiteName: name)!
    defer { defaults.removePersistentDomain(forName: name) }
    let hub = Hub(defaults: defaults)
    #expect(hub.beatTint.rgb == 0x0A84FF)
    let presets = BeatTint.presets.map { $0.tint.rgb }
    #expect(presets.contains(hub.beatTint.rgb))
    #expect(Set(presets).count == presets.count)
    for rgb in presets + [0, 0x143188, 0xFFDD44, 0xCB41A3, 0xFFFFFF] {
        let tint = BeatTint(rgb: rgb)
        hub.beatTint = tint
        #expect(Hub(defaults: defaults).beatTint == tint)
        let brightness = tint.luminance + 0.05
        let contrast = tint.foreground == .black ? brightness / 0.05 : 1.05 / brightness
        #expect(contrast >= 4.5)
    }
    defaults.removeObject(forKey: "beatTint")
    #expect(Hub(defaults: defaults).beatTint.rgb == 0x0A84FF)
}

@MainActor @Test func bluetoothUsesSameTimingInsideAndOutsidePractice() {
    final class Clock { var value = 0 }
    for pace in Pace.allCases {
        for practice in [false, true] {
            let delay = 550
            let slot = pace.slot + 350
            let duration = 550 + 3 * slot + 300
            // Sweep every radio tick through all slots, gaps and final grace.
            for gap in 2...((duration + delay) / 110) {
                let clock = Clock()
                let input = Interaction(now: { clock.value })
                input.reset(pace)
                input.practicing = practice
                input.canSend = {
                    if practice { Issue.record("Practice reached shortcut access") }
                    return false
                }
                var visible: Beat?
                var results = [TapAction]()
                input.onBeat = { visible = $0 }
                input.selectorVisible = { visible?.selection != nil || (visible?.end ?? 0) > clock.value }
                input.onResult = { action, focus in
                    #expect(focus == nil)
                    results.append(action)
                }
                for tick in -1...(gap + 4) {
                    clock.value = 10_000 + tick * 110
                    input.receive(.button(pressed: tick == 0 || tick == gap,
                                          milliseconds: 81_000 + tick * 110), arrived: clock.value)
                    if tick == 1 {
                        #expect(visible?.start == 10_000)
                        #expect(visible?.end == 10_000 + duration + delay)
                        #expect(visible?.active(at: 10_550) == .dictate)
                        #expect(visible?.active(at: 10_000 + duration) == nil)
                    }
                    if tick < gap + 2 { #expect(results.isEmpty) }
                }
                let at = gap * 110 - delay
                let expected: TapAction? = switch at {
                case 550..<(550 + slot): .dictate
                case (700 + slot)..<(700 + 2 * slot): .send
                case (850 + 2 * slot)..<duration: .undo
                default: nil
                }
                #expect(results == (expected.map { [$0] } ?? []))
                if pace == .relaxed && gap == 13 {
                    // Same 1430 ms report. The experimental estimate is 880 ms.
                    #expect(results == [.dictate])
                }
                #expect(!input.isPending && visible == nil)
            }
        }
    }
}

@MainActor @Test func practiceDelayDoesNotAffectUSBOrScreenTaps() {
    final class Clock { var value = 4999 } // Enter Practice before the first press.
    for screen in [true, false] {
        let clock = Clock()
        let input = Interaction(now: { clock.value })
        input.practicing = true
        var visible: Beat?
        input.onBeat = { visible = $0 }
        for t in [5000, 5770] {
            clock.value = t
            if screen {
                input.previewTap()
            } else {
                input.usb(true, at: t)
                input.usb(false, at: t)
            }
        }
        #expect(visible?.selection == .dictate)
        #expect(visible?.timing == BeatTiming(pace: .normal))
        input.cancel()
    }
}

@MainActor @Test func bluetoothPracticeNeverReplaysLateSelections() {
    final class Clock { var value = 0 }
    for fault in ["exit", "gap", "clock disagreement", "timeout", "exit after selection"] {
        let clock = Clock()
        let input = Interaction(now: { clock.value })
        input.practicing = true
        input.onResult = { _, _ in Issue.record("Unexpected action after \(fault)") }
        // Standard Bluetooth Practice Send starts at 1550 ms, or 2100 ms on the report clock.
        for tick in -1...42 {
            let device = 80_000 + tick * 110
            clock.value = 10_000 + tick * 110
            if tick == 19 && fault == "exit" { input.practicing = false }
            if tick == 20 && fault == "clock disagreement" { clock.value -= 110 }
            if tick == 21 && fault == "exit after selection" { input.practicing = false }
            let pressed = tick == 0 || (tick == 20 && fault != "timeout")
            let event: Radio.Signal = tick == 19 && fault == "gap"
                ? .discontinuity(milliseconds: device) : .button(pressed: pressed, milliseconds: device)
            input.receive(event, arrived: clock.value)
        }
        #expect(!input.isPending)
    }
}

@MainActor @Test func practiceUsesDisplayedBeatLengthWithoutRadioDelay() {
    let domain = "practice.tempo." + UUID().uuidString
    let defaults = UserDefaults(suiteName: domain)!
    defer { defaults.removePersistentDomain(forName: domain) }
    let hub = Hub(defaults: defaults)
    hub.prepareControls()
    hub.section = .practice
    var beat: Beat?
    hub.displayBeat = { beat = $0 }
    for link in Preference.allCases {
        hub.preference = link
        for pace in Pace.allCases {
            hub.pace = pace
            hub.tap()
            #expect(beat?.timing.slot == pace.slot + (link.receiverFirst ? 0 : 350))
            #expect(beat?.timing.confirmationDelay == 0)
        }
    }
    hub.section = .device

    final class Clock { var time = 1000 }
    let clock = Clock()
    let input = Interaction(now: { clock.time })
    input.onBeat = { beat = $0 }
    input.previewTap(bluetooth: true)
    clock.time += 1975
    input.previewTap(bluetooth: true)
    #expect(beat?.selection == .send)
    input.cancel()
}

@MainActor @Test func lostSelectorAfterConfirmationCannotSend() {
    final class Clock { var time = 0; var visible = true }
    let clock = Clock()
    let input = Interaction(now: { clock.time })
    input.selectorVisible = { clock.visible }
    var selected: TapAction?
    input.onBeat = { if let action = $0?.selection { selected = action } }
    input.onResult = { _, _ in Issue.record("Hidden choice was committed") }
    for tick in 0...38 {
        clock.time = 10_000 + tick * 110
        clock.visible = tick <= 24
        input.receive(.button(pressed: tick == 1 || tick == 24, milliseconds: clock.time), arrived: clock.time)
    }
    #expect(selected == .send && !input.isPending)
}

@MainActor @Test func selectorMatchesTheDictationBarsOnePointInsetOnBothEdges() throws {
    let beat = Beat(start: 0, timing: BeatTiming(pace: .normal, bluetoothDelay: 550),
                    armed: true, selection: .dictate)
    for scheme in [ColorScheme.light, .dark] {
        for scale in [1, 2] {
            let renderer = ImageRenderer(content: BeatDial(beat: beat, time: 0).environment(\.colorScheme, scheme))
            renderer.scale = CGFloat(scale)
            let pixels = NSBitmapImageRep(cgImage: try #require(renderer.cgImage))
            #expect(pixels.pixelsHigh == 30 * scale)
            // Sample the straight section away from glyphs, including both rims.
            var interior = [Int]()
            for y in 0..<pixels.pixelsHigh {
                let color = try #require(pixels.colorAt(x: 41 * scale, y: y)?.usingColorSpace(.sRGB))
                let delta = scheme == .light ? 1 - color.redComponent : color.redComponent
                if delta < 0.01 { interior.append(y) }
            }
            #expect(interior == Array(scale..<(29 * scale)))
        }
    }
}

@MainActor @Test func selectorFollowsAppearanceWithoutChangingTheChosenFill() throws {
    let beat = Beat(start: 0, timing: BeatTiming(pace: .normal, bluetoothDelay: 550),
                    armed: true, selection: .dictate)
    for scheme in [ColorScheme.light, .dark] {
        for preset in BeatTint.presets {
            let dial = BeatDial(beat: beat, time: 0, tint: preset.tint)
                .environment(\.colorScheme, scheme)
            let renderer = ImageRenderer(content: dial)
            renderer.scale = 2
            let pixels = NSBitmapImageRep(cgImage: try #require(renderer.cgImage))
            #expect(pixels.pixelsWide == 224 && pixels.pixelsHigh == 60)
            let shell = try #require(pixels.colorAt(x: 112, y: 5)?.usingColorSpace(.sRGB))
            #expect(scheme == .light ? shell.redComponent > 0.9 : shell.redComponent < 0.1)
            let fill = try #require(pixels.colorAt(x: 23, y: 30)?.usingColorSpace(.sRGB))
            // Compare in the same renderer color space, including on wide-gamut displays.
            let swatch = ImageRenderer(content: preset.tint.color.frame(width: 8, height: 8))
            let reference = NSBitmapImageRep(cgImage: try #require(swatch.cgImage))
            let expected = try #require(reference.colorAt(x: 4, y: 4)?.usingColorSpace(.sRGB))
            #expect(abs(fill.redComponent - expected.redComponent) < 0.02)
            #expect(abs(fill.greenComponent - expected.greenComponent) < 0.02)
            #expect(abs(fill.blueComponent - expected.blueComponent) < 0.02)
        }
    }
}

@MainActor @Test func beatOrderMigratesOnceAndPreservesBindings() {
    let domain = "beat." + UUID().uuidString
    let defaults = UserDefaults(suiteName: domain)!
    defer { defaults.removePersistentDomain(forName: domain) }
    let hub = Hub(defaults: defaults)
    #expect(hub.order.actions == [.dictate, .send, .undo])
    #expect(Set(BeatOrder.choices).count == 6)
    hub.save(Shortcut(13, [.maskControl, .maskShift]), for: .send)
    for order in BeatOrder.choices {
        hub.order = order
        let restored = Hub(defaults: defaults)
        #expect(restored.order == order)
        #expect(restored.bindings[.send].key == 13)
        #expect(restored.bindings[.undo] == Shortcut.standard(.undo))
    }
    defaults.removeObject(forKey: "beatOrder")
    #expect(Hub(defaults: defaults).order.actions == [.dictate, .undo, .send])
    for invalid in [[1, 1, 3], [3, 4, 2], [1, 2]] {
        #expect(BeatOrder.restored(invalid, upgrading: true) == .legacy)
    }
}

@MainActor @Test(arguments: BeatOrder.choices)
func visualAndPhysicalSlotsFollowOrder(order: BeatOrder) {
    final class Clock { var time = 889 } // The first idle report arrives at 890.
    for (slot, action) in order.actions.enumerated() {
        for source in [Interaction.Source.preview, .usb, .bluetooth] {
            let clock = Clock()
            let input = Interaction(now: { clock.time })
            input.setOrder(order)
            input.practicing = true
            var beat: Beat?
            input.onBeat = { beat = $0 }
            input.onResult = { _, _ in Issue.record("Reordering must cancel a pending choice") }
            if source == .bluetooth {
                let tickToConfirm = [14, 23, 32][slot]
                for tick in -1...tickToConfirm {
                    clock.time = 1000 + tick * 110
                    input.receive(.button(pressed: tick == 0 || tick == tickToConfirm,
                                          milliseconds: clock.time), arrived: clock.time)
                    if tick == 1 { #expect(beat?.active(at: 1975 + slot * 1000) == action) }
                }
            } else {
                for t in [1000, 1800 + slot * 650] {
                    clock.time = t
                    if source == .preview { input.previewTap() }
                    else { input.usb(true, at: t); input.usb(false, at: t) }
                    if t == 1000 { #expect(beat?.active(at: 1800 + slot * 650) == action) }
                }
            }
            #expect(beat?.selection == action)
            input.setOrder(order == .standard ? .legacy : .standard)
            #expect(!input.isPending && beat == nil)
        }
    }
}

@MainActor @Test(arguments: BeatOrder.choices)
func highlightCrossesBothGapsWithoutChangingSelection(order: BeatOrder) throws {
    for pace in Pace.allCases {
        for delay: Int? in [nil, 0, 550, 1100] {
            let timing = BeatTiming(pace: pace, bluetoothDelay: delay, order: order)
            let beat = Beat(start: 8100, timing: timing, armed: true, selection: nil)
            for i in 0..<2 {
                let start = beat.start + timing.window(order.actions[i]).upperBound
                let end = beat.start + timing.window(order.actions[i + 1]).lowerBound
                let from = CGFloat(22 + 34 * i)
                var last = try #require(BeatHighlight.sample(beat, at: start - 1, reduced: false))
                #expect(last.x == from && last.fraction == 1)
                #expect(end - start == 150)
                for time in start..<end {
                    let step = try #require(BeatHighlight.sample(beat, at: time, reduced: false))
                    #expect(step.x >= last.x && step.x - last.x < 0.35)
                    #expect(step.width >= 21 && step.height >= 16 && step.opacity > 0.6)
                    #expect(step.fraction <= last.fraction)
                    #expect(beat.active(at: time) == nil)
                    #expect(BeatHighlight.sample(beat, at: time, reduced: true) == nil)
                    last = step
                }
                let next = try #require(BeatHighlight.sample(beat, at: end, reduced: false))
                #expect(next.x == from + 34 && next.fraction == 0)
                #expect(beat.active(at: end) == order.actions[i + 1])
                #expect(BeatHighlight.sample(beat, at: end, reduced: true)?.fraction == 1)
            }
            #expect(BeatHighlight.sample(beat, at: beat.end, reduced: false) == nil)
        }
    }
}

@MainActor @Test func anUnarmedOrConfirmedBeatCannotSlideToAnotherAction() {
    let timing = BeatTiming(pace: .normal, bluetoothDelay: 550)
    let held = Beat(start: 0, timing: timing, armed: false, selection: nil)
    let confirmed = Beat(start: 0, timing: timing, armed: true, selection: .send)
    for time in [0, 500, 550, 1475, 2475, 3200, 3450, 3950] {
        #expect(BeatHighlight.sample(held, at: time, reduced: false) == nil)
        let locked = BeatHighlight.sample(confirmed, at: time, reduced: false)
        #expect(locked?.x == 56 && locked?.fraction == 1)
    }
}
