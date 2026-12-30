import AppKit
import SwiftUI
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

extension TapAction {
    var symbol: String {
        switch self {
        case .dictate: "mic.fill"
        case .send: "paperplane.fill"
        case .undo: "arrow.uturn.backward"
        }
    }
}

/// Opaque sRGB keeps the picked color stable across display appearances.
struct BeatTint: Equatable {
    static let standard = BeatTint(rgb: 0x0A84FF)
    static let presets: [(tint: BeatTint, label: LocalizedStringKey)] = [
        (BeatTint(rgb: 0x00F900), "绿色"), (BeatTint(rgb: 0x00C7BE), "薄荷色"),
        (.standard, "蓝色"), (BeatTint(rgb: 0xBF5AF2), "紫色"),
        (BeatTint(rgb: 0xFF375F), "粉色"), (BeatTint(rgb: 0xFF9F0A), "橙色"),
    ]
    let rgb: Int

    init(rgb: Int) { self.rgb = rgb & 0xFFFFFF }

    private func channel(_ shift: Int) -> Double { Double((rgb >> shift) & 255) / 255 }
    var color: Color { Color(.sRGB, red: channel(16), green: channel(8), blue: channel(0)) }

    var luminance: Double {
        func linear(_ component: Double) -> Double {
            component <= 0.04045 ? component / 12.92 : pow((component + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(channel(16)) + 0.7152 * linear(channel(8)) + 0.0722 * linear(channel(0))
    }
    var foreground: Color { luminance > 0.179 ? .black : .white }
}

// A single moving highlight follows the recognizer's absolute timeline. Its
// presence during travel never makes a gap selectable.
struct BeatHighlight {
    var x: CGFloat
    var width: CGFloat = 36
    var height: CGFloat = 22
    var fraction: CGFloat
    var opacity: CGFloat = 1
    var outline: CGFloat = 1

    private static func center(_ index: Int) -> CGFloat { 22 + 34 * CGFloat(index) }
    private static func ease(_ u: CGFloat) -> CGFloat { u * u * (3 - 2 * u) }

    static func sample(_ beat: Beat, at time: Int, reduced: Bool) -> Self? {
        let timing = beat.timing
        let actions = timing.order.actions
        if let active = beat.active(at: time), let index = actions.firstIndex(of: active) {
            return Self(x: center(index), fraction: reduced ? 1 : beat.progress(for: active, at: time))
        }
        guard beat.armed, !reduced else { return nil }
        let elapsed = time - beat.start
        for i in 1..<actions.count {
            let start = timing.window(actions[i - 1]).upperBound
            let end = timing.window(actions[i]).lowerBound
            guard elapsed >= start, elapsed < end else { continue }
            let u = CGFloat(elapsed - start) / CGFloat(end - start)
            let travel = ease(u)
            let pulse = sin(.pi * u)
            let pinch = pulse * pulse
            let from = center(i - 1)
            let x = from + 34 * travel
            let width = 36 - 15 * pinch
            // The 36 pt slots overlap by 2 pt. Keep the fill front at that
            // seam while the trailing edge catches up and the next track opens.
            let front = from + 18 - 2 * travel
            let fraction = min(1, max(0, 0.5 + (front - x) / width))
            return Self(x: x, width: width, height: 22 - 6 * pinch, fraction: fraction,
                        opacity: 1 - 0.37 * pinch, outline: 1 - 0.65 * pinch)
        }
        let start = timing.window(actions[0]).lowerBound
        if elapsed >= start - 136, elapsed < start {
            let a = ease(CGFloat(start - elapsed) / 136)
            return Self(x: center(0) - a * 6, width: 36 - a * 18, height: 22 - a * 9,
                        fraction: 0, opacity: (1 - a) * (1 - a), outline: 1 - a)
        }
        // Only draw the tail if the panel is still waiting for a radio report.
        if elapsed >= timing.duration, elapsed < timing.duration + 164, time < beat.end {
            let a = ease(CGFloat(elapsed - timing.duration) / 164)
            return Self(x: center(actions.count - 1) + a * 10, width: 36 - a * 23, height: 22 - a * 11,
                        fraction: 1, opacity: (1 - 0.6 * a) * (1 - a), outline: 1 - a)
        }
        return nil
    }

    static func emphasis(_ action: TapAction, beat: Beat, at time: Int, reduced: Bool) -> CGFloat {
        if reduced || !beat.armed || beat.selection != nil { return beat.active(at: time) == action ? 1 : 0 }
        let window = beat.timing.window(action)
        let elapsed = time - beat.start
        let distance = max(0, window.lowerBound - elapsed, elapsed - window.upperBound)
        return 1 - ease(min(1, CGFloat(distance) / 62))
    }
}

// The curved edge meets the progress position at the middle of the track.
private nonisolated struct BeatFill: Shape {
    let fraction: CGFloat

    func path(in rect: CGRect) -> Path {
        let x = rect.width * fraction
        let bow = 3.5 * sin(fraction * .pi)
        return Path { path in
            path.move(to: .zero)
            path.addLine(to: CGPoint(x: x - bow, y: 0))
            path.addQuadCurve(to: CGPoint(x: x - bow, y: rect.height),
                              control: CGPoint(x: x + bow, y: rect.midY))
            path.addLine(to: CGPoint(x: 0, y: rect.height))
            path.closeSubpath()
        }
    }
}

struct BeatDial: View {
    let beat: Beat
    let time: Int
    var tint: BeatTint = .standard
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let active = beat.active(at: time)
        let dark = scheme == .dark
        let ink: Color = dark ? .white : .black
        let surface: Color = dark ? .black : .white
        let increased = contrast == .increased
        let rim = increased ? ink.opacity(0.65) : Color(.sRGB, white: dark ? 16.0 / 255 : 0.88, opacity: 1)
        let luminance = tint.luminance
        let subtle = dark ? luminance < 0.10 : luminance > 0.30
        let outline = increased || subtle || beat.selection != nil
            ? ink.opacity(increased ? 0.90 : 0.62) : tint.color
        // Hold the same glyph color throughout a sweep. Bright swatches on
        // black (or dark on white) need a contrasting track behind the glyph.
        let invert = dark ? luminance > (increased ? 0.179 : 0.30) : luminance < (increased ? 0.179 : 0.10)
        let shell = Capsule(style: .circular)
        ZStack {
            shell.fill(surface)
            shell.strokeBorder(rim, lineWidth: 1)
            if let highlight = BeatHighlight.sample(beat, at: time, reduced: reduced) {
                shell.fill(invert ? ink.opacity(0.62) : tint.color.opacity(dark ? 0.27 : 0.14))
                    .overlay {
                        BeatFill(fraction: highlight.fraction)
                            .fill(tint.color)
                            .clipShape(shell)
                    }
                    .overlay { shell.strokeBorder(outline.opacity(highlight.outline), lineWidth: 0.95) }
                    .frame(width: highlight.width, height: highlight.height)
                    .opacity(highlight.opacity)
                    .position(x: highlight.x, y: 15)
                    .accessibilityHidden(true)
            }
            HStack(spacing: -2) {
                ForEach(beat.timing.order.actions, id: \.self) { action in
                    let strength = BeatHighlight.emphasis(action, beat: beat, at: time, reduced: reduced)
                    let symbol = Image(systemName: action.symbol)
                        .font(.system(size: 12, weight: .semibold))
                        .frame(width: 36, height: 22)
                    symbol.foregroundStyle(ink.opacity(increased ? 1 : 0.76 + 0.24 * strength))
                        .overlay {
                            if invert { symbol.foregroundStyle(surface).opacity(strength) }
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(action.name)
                        .accessibilityAddTraits(active == action ? .isSelected : [])
                }
            }
        }
        .frame(width: 112, height: 30)
        .environment(\.layoutDirection, .leftToRight)
    }
}

struct BeatAnimation: View {
    let beat: Beat
    let tint: BeatTint
    @Environment(\.accessibilityReduceMotion) private var reduced

    var body: some View {
        if beat.selection != nil {
            BeatDial(beat: beat, time: uptimeMS(), tint: tint)
        } else if reduced {
            let now = uptimeMS()
            let edges = beat.timing.order.actions.flatMap { action in
                let range = beat.timing.window(action)
                return [beat.start + range.lowerBound, beat.start + range.upperBound]
            }
            let dates = edges.filter { $0 > now }.map { Date.now.addingTimeInterval(Double($0 - now) / 1000) }
            TimelineView(.explicit([Date.now] + dates)) { _ in
                BeatDial(beat: beat, time: uptimeMS(), tint: tint)
            }
        } else {
            TimelineView(.animation(minimumInterval: 1.0 / 60)) { _ in
                BeatDial(beat: beat, time: uptimeMS(), tint: tint)
            }
        }
    }
}

struct BeatPlacement {
    // Window Server uses top-left coordinates relative to the primary screen.
    static func capsule(_ rect: CGRect, visible: CGRect, screen: CGRect, top: CGFloat) -> CGRect? {
        let frame = CGRect(x: rect.minX, y: top - rect.maxY, width: rect.width, height: rect.height)
        guard min(abs(frame.midX - visible.midX), abs(frame.midX - screen.midX)) <= 2,
              (0...80).contains(frame.minY - visible.minY) else { return nil }
        // Some clients expose the capsule, others a transparent transcript
        // panel with a 72 × 30 pt capsule at its bottom center.
        if frame.size == CGSize(width: 720, height: 180) {
            return CGRect(x: frame.midX - 36, y: frame.minY, width: 72, height: 30)
        }
        return (68...160).contains(frame.width) && (28...34).contains(frame.height) ? frame : nil
    }

    static func origin(visible: CGRect, screen: CGRect, top: CGFloat, windows: [CGRect]) -> CGPoint {
        let candidates = windows.compactMap { capsule($0, visible: visible, screen: screen, top: top) }
        if candidates.count == 1, let bar = candidates.first {
            return CGPoint(x: (bar.maxX + 8).rounded(), y: (bar.midY - 15).rounded())
        }
        // Keep the same baseline when dictation hasn't started yet.
        return CGPoint(x: (visible.midX + 44).rounded(), y: visible.minY + 16)
    }

    nonisolated static func floatingBounds() -> [CGRect] {
        let info = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
        return (info as? [[String: Any]] ?? []).compactMap { entry in
            guard let layer = entry[kCGWindowLayer as String] as? Int, layer > 0,
                  let bounds = entry[kCGWindowBounds as String] as? NSDictionary,
                  let frame = CGRect(dictionaryRepresentation: bounds), frame.width <= 720, frame.height <= 180
            else { return nil }
            return frame
        }
    }
}

final class BeatPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
    private var expiry: Task<Void, Never>?
    private var placement: Task<Void, Never>?

    init() {
        super.init(contentRect: CGRect(x: 0, y: 0, width: 112, height: 30),
                   styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        animationBehavior = .none
        isReleasedWhenClosed = false
        level = .statusBar
        hidesOnDeactivate = false
        ignoresMouseEvents = true
        isOpaque = false
        hasShadow = false
        backgroundColor = .clear
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle, .transient]
    }

    // Reuse the same non-activating capsule after a withheld confirmation.
    // No new focus snapshot or delayed retry is allowed.
    func showBlocked(_ message: String) {
        expiry?.cancel()
        placement?.cancel()
        if let screen = NSScreen.main {
            setFrameOrigin(BeatPlacement.origin(visible: screen.visibleFrame, screen: screen.frame,
                top: NSScreen.screens.first?.frame.maxY ?? screen.frame.maxY, windows: []))
        }
        let label = Label(message, systemImage: "lock.fill")
            .lineLimit(1).minimumScaleFactor(0.8)
            .font(.callout.weight(.medium))
            .frame(width: 112, height: 30)
            .background(.regularMaterial, in: .capsule)
        let view = NSHostingView(rootView: label)
        view.sizingOptions = []
        view.safeAreaRegions = []
        contentView = view
        orderFrontRegardless()
        expiry = Task { [weak self] in
            do { try await Task.sleep(for: .milliseconds(1300)) } catch { return }
            self?.present(nil)
        }
    }

    func present(_ beat: Beat?, tint: BeatTint = .standard) {
        expiry?.cancel()
        let now = uptimeMS()
        let expiryTime = beat.map { $0.selection == nil ? $0.end : now + 900 } ?? 0
        guard let beat, expiryTime > now, let screen = NSScreen.main else {
            placement?.cancel()
            orderOut(nil)
            contentView = nil
            return
        }
        if !isVisible {
            let visible = screen.visibleFrame
            let frame = screen.frame
            let top = NSScreen.screens.first?.frame.maxY ?? frame.maxY
            func position(_ bounds: [CGRect]) -> CGPoint {
                BeatPlacement.origin(visible: visible, screen: frame, top: top, windows: bounds)
            }
            setFrameOrigin(position([]))
            // Never block the button recognizer on a Window Server query.
            placement = Task { [weak self] in
                let bounds = await Task.detached { BeatPlacement.floatingBounds() }.value
                guard !Task.isCancelled, let self, self.isVisible else { return }
                self.setFrameOrigin(position(bounds))
            }
        }
        let animation = BeatAnimation(beat: beat, tint: tint)
        if let view = contentView as? NSHostingView<BeatAnimation> {
            view.rootView = animation
        } else {
            let view = NSHostingView(rootView: animation)
            view.sizingOptions = []
            view.safeAreaRegions = []
            contentView = view
        }
        if !isVisible { orderFrontRegardless() }
        // A missing release or a stalled link cannot keep a timeline alive.
        expiry = Task { [weak self] in
            do { try await Task.sleep(for: .milliseconds(max(1, expiryTime - uptimeMS()))) } catch { return }
            self?.present(nil)
        }
    }
}
