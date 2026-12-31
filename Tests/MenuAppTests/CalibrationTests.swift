import SwiftUI
import Testing
import RemoteCore
@testable import MenuApp

@MainActor private final class CalibrationRun {
    let pace: Pace
    let order: BeatOrder
    var time = 8000
    var device = 38500
    var hidden = false
    var displayedActions: [TapAction] = []
    lazy var session = Calibration(pace: pace, order: order, now: { [unowned self] in self.time },
                                   windowVisible: { [unowned self] in !self.hidden })

    init(_ pace: Pace = .normal, order: BeatOrder = .standard) {
        self.pace = pace
        self.order = order
    }

    func report(_ pressed: Bool = false, late: Int = 0, buttonAt: Int? = nil) {
        let previous = session.beat?.selection
        session.receive(.button(pressed: pressed, milliseconds: device), arrived: time - late, buttonAt: buttonAt)
        if let action = session.beat?.selection, action != previous { displayedActions.append(action) }
        time += 110
        device += 110
    }

    func idle(_ count: Int) { for _ in 0..<count { report() } }

    func select(_ action: TapAction, delay: Int) {
        idle(20)
        let timing = BeatTiming(pace: pace, bluetoothDelay: delay, order: order)
        let gap = timing.window(action).lowerBound + timing.slot / 2 + delay
        report(true)
        idle((gap + 55) / 110 - 1)
        report(true)
        idle(2)
    }
}

@MainActor @Test func calibrationChecksThePressByteEvenWhenTheReportIsFresh() {
    for age in [-1, 169, 170] {
        let run = CalibrationRun()
        run.idle(19)
        run.report(late: 65)
        run.report(true, buttonAt: run.time - age)
        #expect(run.session.phase == (age == 169 ? .active : .failed))
    }
}

@MainActor @Test func calibrationCannotUseAConfirmationBeforeItsTargetLitUp() {
    for offset in [-1, 0, 1] {
        let run = CalibrationRun()
        run.idle(20)
        run.report(true)
        run.idle(4)
        run.report(late: 10)
        // The raw report at 660 ms fits exactly at the 110 ms margin
        // for a zero delay. Its button byte must still be at or after 550.
        run.report(true, buttonAt: run.time - 110 + offset)
        run.idle(2)
        run.select(.send, delay: 0)
        run.select(.undo, delay: 0)
        #expect(run.session.phase == (offset < 0 ? .failed : .resting))
        #expect(run.session.approvedDelay == nil)
    }
}

@MainActor @Test(arguments: BeatOrder.choices)
func calibrationUsesIndependentChecksThenWaitsForTimeout(order: BeatOrder) {
    let actions = order.actions
    let verification = [actions[1], actions[2], actions[0]]
    for pace in Pace.allCases {
        for delay in [0, 220, 550, 880] {
            let run = CalibrationRun(pace, order: order)
            for action in actions {
                run.select(action, delay: delay)
                #expect(run.session.phase == .resting)
                #expect(run.session.approvedDelay == nil)
                #expect(run.displayedActions.isEmpty)
            }
            for action in verification {
                #expect(run.session.target == action)
                run.select(action, delay: delay)
                #expect(run.session.recognized == action)
                #expect(run.session.approvedDelay == nil)
            }
            #expect(run.displayedActions == verification)
            run.idle(20)
            #expect(run.session.target == nil)
            run.report(true)
            run.idle(10)
            #expect(run.session.phase == .active && run.session.approvedDelay == nil)
            run.idle(45)
            #expect(run.session.phase == .complete)
            #expect(abs((run.session.approvedDelay ?? -999) - delay) <= 55)
            #expect(run.session.beat == nil)
            run.session.stop()
            #expect(run.session.approvedDelay == nil)
        }
    }
}

@MainActor @Test func calibrationRejectsFaultsAndUnverifiedActions() {
    for fault in ["outlier", "wrong", "timeout press", "stale", "loss", "duplicate", "bounce", "hidden", "extra", "early", "cancel"] {
        let run = CalibrationRun()
        run.select(.dictate, delay: 550)
        run.select(.send, delay: 550)
        run.select(.undo, delay: fault == "outlier" ? 1000 : 550)
        run.idle(20)
        switch fault {
        case "outlier": break
        case "wrong":
            run.select(.undo, delay: 550)
            #expect(run.session.recognized == .undo)
        case "timeout press":
            for action in [TapAction.send, .undo, .dictate] { run.select(action, delay: 550) }
            run.select(.dictate, delay: 550)
        case "stale": run.report(true, late: 180)
        case "loss":
            run.report(true)
            run.device += 110
            run.report()
        case "duplicate":
            run.report(true)
            run.device -= 110
            run.report()
        case "bounce":
            run.report(true)
            run.report(true)
        case "hidden":
            run.report(true)
            run.hidden = true
        case "early":
            run.report(true)
            run.idle(2)
            run.report(true)
        case "extra":
            run.report(true)
            run.idle(23)
            run.report(true)
            run.report()
            run.report(true)
        default:
            run.report(true)
            run.session.stop()
        }
        run.idle(60)
        #expect(run.session.phase == .failed, "\(fault)")
        #expect(run.session.approvedDelay == nil && run.session.beat == nil)
    }
}

@MainActor @Test func profileIsScopedAndCanBeRemoved() {
    let domain = "calibration." + UUID().uuidString
    let defaults = UserDefaults(suiteName: domain)!
    defer { defaults.removePersistentDomain(forName: domain) }
    let id = "fixture-device-one"
    let a = CalibrationProfile(transmitter: id, pace: .normal, defaults: defaults)
    let b = CalibrationProfile(transmitter: id, pace: .fast, defaults: defaults)
    let c = CalibrationProfile(transmitter: "fixture-device-two", pace: .normal, defaults: defaults)
    a.save(420, in: defaults)
    a.save(9999, in: defaults)
    #expect(CalibrationProfile(transmitter: id, pace: .normal, defaults: defaults).load(defaults) == 420)
    #expect(b.load(defaults) == nil && c.load(defaults) == nil)
    #expect(!defaults.persistentDomain(forName: domain)!.description.contains(id))
    a.save(nil, in: defaults)
    #expect(a.load(defaults) == nil)
}

@MainActor @Test func personalizedTimingIsIdenticalInNormalAndPractice() {
    for practice in [true, false] {
        let run = CalibrationRun()
        let controls = Interaction(now: { run.time })
        controls.practicing = practice
        controls.setBluetoothDelay(210)
        var chosen = [TapAction]()
        controls.onBeat = { beat in if let beat { #expect(beat.timing.confirmationDelay == 210) } }
        controls.onResult = { action, focus in chosen.append(action); #expect(focus == nil) }
        for tick in 0...40 {
            controls.receive(.button(pressed: tick == 1 || tick == 9, milliseconds: tick * 110 + 5000), arrived: run.time)
            run.time += 110
        }
        #expect(chosen == [.dictate])
    }
}

@MainActor @Test func calibrationFitsPracticePane() {
    let run = CalibrationRun()
    let hub = Hub()
    let view = NSHostingView(rootView: CalibrationPane(hub: hub, session: run.session))
    let initial = view.fittingSize
    func check() {
        view.layoutSubtreeIfNeeded()
        let size = view.fittingSize
        #expect(size.width <= 480 && size.height <= 340)
        #expect(size.height == initial.height)
    }
    check()
    run.idle(20)
    check()
    run.report(true)
    run.report()
    #expect(run.session.beat?.armed == true)
    check()
    run.session.stop()
    check()
}

@MainActor @Test func calibrationKeepsTheTimelineInsideTheSession() {
    let run = CalibrationRun()
    run.idle(20)
    #expect(run.session.beat == nil)
    let start = run.time
    run.report(true)
    #expect(run.session.beat?.armed == false)
    run.report()
    #expect(run.session.beat?.start == start)
    #expect(run.session.beat?.active(at: start + 950) == .dictate)
    #expect(run.session.beat?.active(at: start + 1950) == .send)
    #expect(run.session.beat?.active(at: start + 2950) == .undo)
    run.idle(12)
    run.report(true)
    #expect(run.session.beat == nil)
    run.idle(2)
    #expect(run.session.round == 1)
    run.idle(20)
    run.report(true)
    run.hidden = true
    run.report()
    #expect(run.session.phase == .failed)
    #expect(run.session.beat == nil && run.session.approvedDelay == nil)
}

@MainActor @Test func firstUseBlocksShortcutsUntilTheCurrentProfileIsVerified() throws {
    let domain = "first-use." + UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName: domain))
    defer { defaults.removePersistentDomain(forName: domain) }
    let hub = Hub(defaults: defaults)
    hub.prepareControls()
    hub.setControlLink(.bluetooth, transmitter: "one")
    #expect(hub.requiresCalibration && !hub.controlsEnabled && !hub.ready)
    hub.startGuidedCalibration()
    let first = try #require(hub.calibration)
    #expect(hub.practicing && hub.section == .practice)
    hub.startGuidedCalibration()
    #expect(hub.calibration === first)
    hub.applyCalibration()
    #expect(hub.requiresCalibration)
    hub.cancelCalibration()
    hub.section = .device
    #expect(!hub.practicing && hub.calibration == nil && !hub.controlsEnabled)
    hub.startGuidedCalibration()
    #expect(hub.calibration != nil)
    hub.setControlLink(nil, transmitter: nil)
    #expect(hub.calibration == nil && !hub.controlsEnabled)
    hub.setControlLink(.usb, transmitter: nil)
    #expect(!hub.requiresCalibration && hub.controlsEnabled)
    hub.setControlLink(.bluetooth, transmitter: nil)
    #expect(hub.requiresCalibration && !hub.controlsEnabled)
}

@MainActor @Test func firstUseReusesOnlyTheSavedTransmitterAndPace() throws {
    let domain = "saved-timing." + UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName: domain))
    defer { defaults.removePersistentDomain(forName: domain) }
    let saved = CalibrationProfile(transmitter: "one", pace: .normal, defaults: defaults)
    saved.save(0, in: defaults)
    let hub = Hub(defaults: defaults)
    hub.pace = .normal
    hub.setControlLink(.bluetooth, transmitter: "one")
    hub.startGuidedCalibration()
    #expect(hub.calibration == nil && !hub.requiresCalibration && hub.controlsEnabled)
    hub.pace = .fast
    #expect(hub.requiresCalibration && !hub.controlsEnabled)
    hub.startGuidedCalibration()
    hub.pace = .normal
    #expect(hub.calibration == nil && hub.calibratedDelay == 0)
    hub.setControlLink(.bluetooth, transmitter: "two")
    #expect(hub.requiresCalibration && !hub.controlsEnabled)
    hub.setControlLink(.bluetooth, transmitter: "one")
    #expect(hub.controlsEnabled && hub.calibratedDelay == 0)
    saved.save(nil, in: defaults)
    let reopened = Hub(defaults: defaults)
    reopened.setControlLink(.bluetooth, transmitter: "one")
    #expect(reopened.requiresCalibration && !reopened.controlsEnabled)
}
