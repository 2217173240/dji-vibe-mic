import SwiftUI

/// A background result must not take the insertion point or turn a Return
/// intended for another application into an installation.
final class UpdatePanel {
    private var panel: NSPanel?

    func close() {
        panel?.close()
        panel = nil
    }

    func show(_ result: SoftwareUpdate.Result, update: SoftwareUpdate, openDevice: @escaping () -> Void) {
        close()
        let panel = NSPanel(contentRect: .zero, styleMask: [.titled, .closable, .nonactivatingPanel],
                            backing: .buffered, defer: false)
        panel.title = localized("软件更新")
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        let content = NSHostingView(rootView: UpdateMessage(
            result: result, update: update, managed: BrewUpgrade.managed,
            dismiss: { [weak self] in self?.close() }, openDevice: openDevice))
        panel.setContentSize(content.fittingSize)
        panel.contentView = content
        panel.center()
        self.panel = panel
        panel.orderFrontRegardless()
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
