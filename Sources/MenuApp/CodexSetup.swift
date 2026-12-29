import AppKit
import SwiftUI
import MicAudio
import RemoteCore

/// A user-opened reference panel. The only request sent to the other app
/// is its documented Settings URL. Keep the panel usable even if it fails.
final class CodexSetup: NSObject, NSWindowDelegate {
    nonisolated static let bundleID = "com.openai.codex"
    nonisolated static let settings = URL(string: "codex://settings")!

    private let panel = NSPanel(
        contentRect: .zero, styleMask: [.titled, .closable, .nonactivatingPanel],
        backing: .buffered, defer: false)
    private let shortcut: Shortcut
    private var onClose: (() -> Void)?
    private var unavailable = false
    private var examples = false

    init(shortcut: Shortcut, onClose: @escaping () -> Void) {
        self.shortcut = shortcut
        self.onClose = onClose
        super.init()
        panel.titlebarAppearsTransparent = true
        panel.isReleasedWhenClosed = false
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.isMovableByWindowBackground = true
        panel.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary, .transient]
        panel.delegate = self
    }

    func show() {
        render()
        panel.orderFrontRegardless()
        Task { [weak self] in
            guard self?.onClose != nil else { return }
            let opened = await Self.openSettings()
            guard let self, onClose != nil else { return }
            if !opened {
                unavailable = true
                render()
            }
            panel.orderFrontRegardless()
        }
    }

    private static func openSettings() async -> Bool {
        let workspace = NSWorkspace.shared
        guard let url = workspace.urlForApplication(withBundleIdentifier: bundleID) else { return false }
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.promptsUserIfNeeded = false
        let app = try? await workspace.open([settings], withApplicationAt: url, configuration: configuration)
        return app?.bundleIdentifier == bundleID
    }

    // Keep the top trailing corner in place when switching between the
    // localized diagram and the original screenshots, even after a drag.
    func render() {
        panel.title = localized("配置 Codex")
        let view = NSHostingView(
            rootView: CodexGuide(
                shortcut: shortcut, unavailable: unavailable, examples: examples,
                toggle: { [weak self] in
                    self?.examples.toggle()
                    self?.render()
                }, done: { [weak self] in self?.close() })
                .environment(\.locale, AppLanguage.shared.locale))
        let screen = panel.isVisible ? panel.screen : NSScreen.main
        let anchor = panel.isVisible ? panel.frame : screen?.visibleFrame.insetBy(dx: 18, dy: 24) ?? .zero
        let size = view.fittingSize
        view.sizingOptions = []
        panel.contentView = view
        var frame = panel.frameRect(forContentRect: NSRect(origin: .zero, size: size))
        frame.origin = NSPoint(x: anchor.maxX - frame.width, y: anchor.maxY - frame.height)
        panel.setFrame(panel.constrainFrameRect(frame, to: screen), display: true)
    }

    func close() { panel.close() }

    #if DEBUG
        // Render only this panel for documentation, without opening the client.
        func preview(examples: Bool, unavailable: Bool = false) -> NSPanel {
            self.examples = examples
            self.unavailable = unavailable
            render()
            return panel
        }
    #endif

    func windowWillClose(_ notification: Notification) {
        let finish = onClose
        onClose = nil
        finish?()
    }
}

struct CodexGuide: View {
    let shortcut: Shortcut
    let unavailable: Bool
    let examples: Bool
    let toggle: () -> Void
    let done: () -> Void

    static func imageURL(_ name: String, in bundle: Bundle = .main) -> URL? {
        bundle.url(forResource: name, withExtension: "png", subdirectory: "Codex")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if unavailable {
                HStack {
                    Text("无法打开 ChatGPT 设置。")
                    Link("查看配置指南", destination: ProjectLinks.codex)
                }
                .font(.callout)
            }
            step(1, "在设置侧栏中选择「语音」")
            VStack(alignment: .leading, spacing: 8) {
                step(2, "在「常规」中选择麦克风")
                if examples {
                    screenshot("Microphone")
                } else {
                    HStack {
                        Text("麦克风")
                        Spacer()
                        HStack(spacing: 6) {
                            Text(verbatim: "\(VM_DEVICE_NAME) (Virtual)")
                            Image(systemName: "chevron.down").imageScale(.small)
                        }
                        .padding(.horizontal, 9).padding(.vertical, 5)
                        .background(Color.accentColor.opacity(0.1), in: .rect(cornerRadius: 7))
                        .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(Color.accentColor, lineWidth: 1.5))
                    }
                    .padding(11)
                    .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 11))
                }
            }
            VStack(alignment: .leading, spacing: 8) {
                step(3, "在「听写」中设置单击快捷键")
                if examples {
                    screenshot("SingleTap")
                    HStack {
                        Text("当前听写快捷键")
                        Keycaps(shortcut: shortcut)
                    }
                } else {
                    VStack(alignment: .leading, spacing: 7) {
                        Text("全局听写").padding(.horizontal, 8)
                        HStack(spacing: 6) {
                            Image(systemName: "arrow.turn.down.right").foregroundStyle(.secondary)
                                .accessibilityHidden(true)
                            Text("单击快捷键").lineLimit(2)
                            Spacer(minLength: 2)
                            Keycaps(shortcut: shortcut).fixedSize()
                        }
                        .padding(.horizontal, 8).padding(.vertical, 6)
                        .background(Color.accentColor.opacity(0.1), in: .rect(cornerRadius: 7))
                        .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(Color.accentColor, lineWidth: 1.5))
                    }
                    .padding(10)
                    .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 11))
                }
            }
            HStack {
                Button(action: toggle) {
                    Label(
                        examples ? "返回步骤" : "查看截图",
                        systemImage: examples ? "chevron.backward" : "photo")
                }
                .buttonStyle(.link)
                Spacer()
                Button("完成", action: done).buttonStyle(.borderedProminent)
            }
        }
        .padding(.horizontal, 20).padding(.top, 8).padding(.bottom, 18)
        .frame(width: examples ? 492 : 380, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func step(_ number: Int, _ title: LocalizedStringKey) -> some View {
        HStack(spacing: 8) {
            Text(verbatim: String(number))
                .font(.system(.callout, design: .rounded, weight: .semibold))
                .foregroundStyle(.tint)
                .frame(width: 21, height: 21)
                .background(Color.accentColor.opacity(0.12), in: .circle)
            Text(title).fontWeight(.medium)
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func screenshot(_ name: String) -> some View {
        if let url = Self.imageURL(name), let image = NSImage(contentsOf: url) {
            Image(nsImage: image).resizable().scaledToFit().clipShape(.rect(cornerRadius: 10))
                .accessibilityLabel(name == "Microphone" ? "麦克风" : "单击快捷键")
        }
    }
}
