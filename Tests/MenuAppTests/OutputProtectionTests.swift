import Foundation
import Testing
@testable import MenuApp

private let headphones = Data([1])
private let speaker = Data([2])
private let display = Data([3])

private extension OutputHistory {
    mutating func event(_ selection: Selection, at time: Int, window: Int? = 6000,
                        available: Bool = true) -> Bool {
        observe(selection, targetAvailable: available, window: window, now: time)
    }
}

@Test func alreadyOnDJIHasNoImplicitSpeakerFallback() {
    var h = OutputHistory()
    #expect(h.event(.headset, at: 0) == false)
    #expect(h.reason == .noHistory && h.target == nil)
    #expect(h.event(.unknown, at: 5) == false)
    #expect(h.event(.headset, at: 200) == false)
    #expect(h.conflicts == 1)
}

@Test func playbackAndAlertsRememberIndependentChoicesAcrossDeviceIDs() {
    var main = OutputHistory()
    var alerts = OutputHistory()
    #expect(main.event(.other(headphones), at: 10) == false)
    #expect(alerts.event(.other(speaker), at: 10) == false)
    #expect(main.event(.other(display), at: 100) == false)
    #expect(main.event(.unknown, at: 140) == false)
    #expect(main.event(.headset, at: 200) == true)
    #expect(alerts.event(.headset, at: 200) == true)
    #expect(main.target == display && alerts.target == speaker)
    #expect(main.restored == 0 && alerts.restored == 0)
    #expect(main.event(.other(display), at: 230) == false)
    #expect(alerts.event(.other(speaker), at: 250) == false)
    #expect(main.restored == 1 && alerts.restored == 1)
}

@Test func losingHeadphonesDoesNotPromoteTheAutomaticSpeakerFallback() {
    var h = OutputHistory()
    #expect(h.event(.other(headphones), at: 0) == false)
    #expect(h.event(.other(speaker), at: 100, available: false) == false)
    #expect(h.event(.other(speaker), at: 150, available: false) == false)
    #expect(h.event(.headset, at: 200, available: false) == false)
    #expect(h.target == headphones && h.reason == .unavailable)
    #expect(h.event(.headset, at: 800) == true)
    #expect(h.target == headphones)
    #expect(h.event(.other(headphones), at: 860) == false)
    #expect(h.restored == 1)
}

@Test func repeatedNotificationsAndCompetingManagersCannotLoop() {
    var h = OutputHistory()
    #expect(h.event(.other(display), at: 0) == false)
    #expect(h.event(.headset, at: 10) == true)
    for t in 11...510 { #expect(h.event(.headset, at: t) == false) }
    #expect(h.reason == .unconfirmed && h.conflicts == 1 && h.restored == 0)
    #expect(h.event(.other(headphones), at: 520) == false)
    #expect(h.target == headphones && h.restored == 0)
    #expect(h.event(.headset, at: 540) == false)
    #expect(h.event(.headset, at: 560, window: 6560) == false)
    #expect(h.reason == .cooldown)
    #expect(h.event(.headset, at: 4000, window: 6560) == false)
    #expect(h.event(.other(headphones), at: 4100) == false)
    #expect(h.event(.headset, at: 7000, window: 13000) == true)
    h.rejected()
    #expect(h.event(.headset, at: 7100, window: 13000) == false)
    #expect(h.reason == .rejected)
}

@Test func manualChangesOutsideArrivalDoNotTriggerWrites() {
    var h = OutputHistory()
    #expect(h.event(.other(speaker), at: 0) == false)
    #expect(h.event(.headset, at: 12000, window: nil) == false)
    #expect(h.reason == .outsideWindow)
    #expect(h.event(.other(headphones), at: 12500, window: nil) == false)
    #expect(h.target == headphones)
    #expect(h.event(.headset, at: 15000, window: 21000) == true)
    #expect(h.event(.other(display), at: 15010) == false)
    #expect(h.restored == 0 && h.target == display)
}

@MainActor @Test func protectionDefaultsOnAndOptOutPersists() throws {
    let domain = "protection." + UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName: domain))
    defer { defaults.removePersistentDomain(forName: domain) }
    let hub = Hub(defaults: defaults)
    #expect(hub.protectPlayback)
    hub.protectPlayback = false
    #expect(!Hub(defaults: defaults).protectPlayback)
    #expect(hub.diagnosticSummary.contains("Playback protection off"))
}

@Test func onlyAnArrivingOutputArmsRecovery() {
    var a = PlaybackArrivals()
    a.update([5], now: 1)
    #expect(a.window(5, now: 6000) == 6001)
    a.update([5, 7], now: 6001)
    #expect(a.window(5, now: 6001) == nil)
    #expect(a.window(7, now: 6001) == 12001)
    a.update([5], now: 6002)
    #expect(a.window(7, now: 6002) == nil)
    a.update([5, 7], now: 6080)
    #expect(a.window(7, now: 6100) == 12080)
    #expect(a.window(nil, now: 6100) == nil)
}

@Test func returningHeadphonesNotSelectedDoesNotAuthorizeEitherRoute() {
    var h = OutputHistory()
    #expect(h.event(.other(headphones), at: 0) == false)
    #expect(h.event(.other(speaker), at: 30, available: false) == false)
    #expect(h.event(.other(speaker), at: 500, available: true) == false)
    #expect(h.event(.other(speaker), at: 510, available: false) == false)
    #expect(h.event(.headset, at: 800) == false)
    #expect(h.target == nil)
    #expect(h.event(.other(display), at: 1000) == false)
    #expect(h.target == display)
}

@Test func overlappingArrivalsCannotRearmAnEarlierOutput() {
    var arrivals = PlaybackArrivals()
    var history = OutputHistory()
    #expect(history.event(.other(headphones), at: 0) == false)

    arrivals.update([5], now: 100)
    #expect(history.event(.headset, at: 100, window: arrivals.window(5, now: 100)) == true)
    #expect(history.event(.other(headphones), at: 150) == false)
    arrivals.update([5, 7], now: 200)
    #expect(history.event(.headset, at: 200, window: arrivals.window(7, now: 200)) == false)
    #expect(history.reason == .cooldown)

    // Both windows remain open when the write cooldown expires.
    #expect(history.event(.headset, at: 3100, window: arrivals.window(5, now: 3100)) == false)
    #expect(history.event(.headset, at: 3200, window: arrivals.window(7, now: 3200)) == false)

    arrivals.update([7], now: 6500)
    arrivals.update([5, 7], now: 6600)
    #expect(history.event(.headset, at: 6600, window: arrivals.window(5, now: 6600)) == true)
}
