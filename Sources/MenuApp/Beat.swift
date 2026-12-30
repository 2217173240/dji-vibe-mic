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
        // The adjacent dictation bar is 30 pt tall including a 1 pt rim.
        // Keep a solid 28 pt interior independent of the desktop underneath.
        let rim = increased ? ink.opacity(0.65) : Color(.sRGB, white: dark ? 16.0 / 255 : 0.88, opacity: 1)
        // Keep the selected swatch intact. Use a neutral outline when the
        // tint itself has less than 3:1 contrast with the capsule.
        let subtle = dark ? tint.luminance < 0.10 : tint.luminance > 0.30
        let outline = increased || subtle || beat.selection != nil
            ? ink.opacity(increased ? 0.90 : 0.62) : tint.color
        HStack(spacing: -2) {
            ForEach(beat.timing.order.actions, id: \.self) { action in
                let highlighted = action == active
                let icon = Image(systemName: action.symbol)
                    .font(.system(size: 12, weight: .semibold))
                    .frame(width: 36, height: 22)
                let fraction = reduced ? 1 : beat.progress(for: action, at: time)
                icon.foregroundStyle(ink.opacity(highlighted || increased ? 1 : 0.76))
                    .background {
                        if highlighted {
                            Capsule().fill(subtle ? ink.opacity(0.14) : tint.color.opacity(dark ? 0.30 : 0.19))
                        }
                    }
                    .overlay {
                        if highlighted {
                            // Reveal the fill and its contrasting glyph together.
                            // Both layers keep the same center throughout the sweep.
                            icon.foregroundStyle(tint.foreground)
                                .background(tint.color, in: .capsule)
                                .mask(alignment: .leading) {
                                    Rectangle().frame(width: 36 * fraction)
                                }
                            Capsule(style: .circular).strokeBorder(outline, lineWidth: 1)
                        }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(action.name)
                    .accessibilityAddTraits(highlighted ? .isSelected : [])
            }
        }
        .frame(width: 112, height: 30)
        .background(surface, in: Capsule(style: .circular))
        .overlay(Capsule(style: .circular).strokeBorder(rim, lineWidth: 1))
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
