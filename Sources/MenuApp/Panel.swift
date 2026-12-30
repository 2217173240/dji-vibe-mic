import SwiftUI
import RemoteCore

struct Panel: View {
    let hub: Hub
    let open: (Hub.Section) -> Void

    var body: some View {
        VStack(spacing: 0) {
            ForEach(hub.visibleActions, id: \.self) { gesture in
                Button {
                    open(.shortcuts)
                } label: {
                    HStack(spacing: 8) {
                        ActionLabel(gesture: gesture, order: hub.dictationOnly ? nil : hub.order)
                        Spacer(minLength: 4)
                        Keycaps(shortcut: hub.bindings[gesture])
                    }
                    .padding(.horizontal, 8)
                    .frame(height: 31)
                    .contentShape(.rect)
                }
                .buttonStyle(HoverStyle())
                .help(localized("更改\(hub.dictationOnly ? gesture.name : hub.order.label(gesture))快捷键"))
            }
            Divider().padding(.horizontal, 6).padding(.vertical, 5)
            HStack(spacing: 4) {
                Button {
                    hub.paused.toggle()
                } label: {
                    Image(systemName: hub.paused ? "play.fill" : "pause.fill")
                        .font(.system(size: 12, weight: .medium))
                        .frame(width: 28, height: 28)
                }
                .help(hub.paused ? localized("启动监听") : localized("暂停监听"))
                .accessibilityLabel(hub.paused ? localized("启动监听") : localized("暂停监听"))
                Button {
                    open(.device)
                } label: {
                    Text(hub.status).font(.callout).foregroundStyle(.secondary)
                        .padding(.horizontal, 5)
                        .frame(height: 28)
                        .contentShape(.rect)
                }
                .accessibilityLabel("设备设置")
                .accessibilityValue(hub.status)
                .help(hub.hint ?? localized("设备设置"))
                Spacer(minLength: 8)
                Button {
                    open(hub.section)
                } label: {
                    Image(systemName: "gearshape").frame(width: 28, height: 28)
                }
                .keyboardShortcut(",", modifiers: .command)
                .help("设置")
                .accessibilityLabel("设置")
                Button {
                    NSApp.terminate(nil)
                } label: {
                    Image(systemName: "power").frame(width: 28, height: 28)
                }
                .keyboardShortcut("q", modifiers: .command)
                .help("退出")
                .accessibilityLabel("退出")
            }
            .buttonStyle(HoverStyle())
            .padding(.horizontal, 4)
        }
        .padding(9)
        .frame(minWidth: 236)
        .fixedSize()
    }
}

private struct HoverStyle: ButtonStyle {
    @ViewState private var hovering = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(.rect)
            .background(
                .primary.opacity(configuration.isPressed ? 0.12 : hovering ? 0.055 : 0), in: .rect(cornerRadius: 9)
            )
            .onHover { hovering = $0 }
    }
}
