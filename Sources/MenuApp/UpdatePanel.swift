import SwiftUI

/// A background result must not take the insertion point or turn a Return
/// intended for another application into an installation.
final class UpdatePanel: NSObject, NSWindowDelegate {
    private var panel: NSPanel?

    func close() {
        panel?.close()
    }

    func windowWillClose(_ notification: Notification) {
        guard let panel, notification.object as? NSWindow === panel else { return }
        panel.parent?.removeChildWindow(panel)
        self.panel = nil
    }

    // Child windows follow translations automatically. Settings also resizes
    // from its top edge when the tab, connection or update status changes.
    func follow(_ window: NSWindow?) {
        guard let panel, let window, window.isVisible, !window.isMiniaturized else { return }
        Self.align(panel, over: window)
        if panel.parent !== window {
            panel.isMovable = false
            window.addChildWindow(panel, ordered: .above)
        }
    }

    static func align(_ panel: NSPanel, over window: NSWindow) {
        let host = window.frame
        let size = panel.frame.size
        let origin = NSPoint(x: host.midX - size.width / 2, y: host.midY - size.height / 2)
        var target = NSRect(origin: origin, size: size)
        if let bounds = window.screen?.visibleFrame {
            target.origin.x = max(bounds.minX, min(target.minX, bounds.maxX - size.width))
            target.origin.y = max(bounds.minY, min(target.minY, bounds.maxY - size.height))
        }
        panel.setFrameOrigin(target.origin)
    }

    func show(_ result: SoftwareUpdate.Result, update: SoftwareUpdate, parent: NSWindow?,
              openDevice: @escaping () -> Void) {
        close()
        let panel = NSPanel(contentRect: .zero, styleMask: [.titled, .closable, .nonactivatingPanel],
                            backing: .buffered, defer: false)
        panel.title = localized("软件更新")
        panel.isReleasedWhenClosed = false
        panel.delegate = self
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        let content = NSHostingView(rootView: UpdateMessage(
            result: result, update: update, managed: BrewUpgrade.managed,
            dismiss: { [weak self] in self?.close() }, openDevice: openDevice))
        panel.setContentSize(content.fittingSize)
        content.sizingOptions = []
        panel.contentView = content
        self.panel = panel
        follow(parent)
        if panel.parent == nil {
            panel.center()
            panel.orderFrontRegardless()
        } else {
            panel.orderFront(nil)
        }
    }
}

struct UpdateMessage: View {
    let result: SoftwareUpdate.Result
    let update: SoftwareUpdate
    let managed: Bool
    let dismiss: () -> Void
    let openDevice: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            switch result {
            case .available(let release):
                HStack {
                    Text(localized("发现新版本")).font(.headline)
                    Spacer()
                    Text(verbatim: "\(update.current) → \(release.version)").foregroundStyle(.secondary)
                }
                if let notes = release.summary(for: AppLanguage.shared.code) {
                    Text(verbatim: notes).fixedSize(horizontal: false, vertical: true)
                }
                if update.driverChanges {
                    Text(localized("更新音频组件需要管理员授权。系统可能要在下次重启后才能加载新版本。"))
                        .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                HStack {
                    Link(localized("查看发行说明"), destination: ProjectLinks.notes(release.version))
                    Spacer()
                    Button(localized("稍后"), action: dismiss).keyboardShortcut(.cancelAction)
                    if managed {
                        Button(localized("更新")) {
                            dismiss()
                            guard update.candidate == release else { return }
                            openDevice()
                            update.install()
                        }
                        .buttonStyle(.borderedProminent)
                    } else {
                        Link(localized("迁移说明"), destination: ProjectLinks.migrate)
                    }
                }
            case .current:
                HStack {
                    Text(localized("已是最新")).font(.headline)
                    Text(verbatim: update.current.description).foregroundStyle(.secondary)
                    Spacer()
                    Button(localized("好"), action: dismiss)
                }
            case .failed(let issue):
                Text(localized("未能检查更新")).font(.headline)
                HStack {
                    Text(localizedKey(issue.rawValue)).foregroundStyle(.secondary)
                    Spacer()
                    Button(localized("稍后"), action: dismiss).keyboardShortcut(.cancelAction)
                    Button(localized("重试")) { dismiss(); update.check() }
                }
            }
        }
        .padding(20)
        .frame(width: 408)
        .fixedSize(horizontal: false, vertical: true)
        .environment(\.locale, AppLanguage.shared.locale)
    }
}
