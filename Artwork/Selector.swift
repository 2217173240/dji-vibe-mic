import AppKit
import SwiftUI
import RemoteCore

// Standalone documentation renderer. BeatPanel is compiled alongside BeatDial
// but never opened. No Bluetooth, accessibility or screen capture is involved.
nonisolated func uptimeMS() -> Int { Int(ProcessInfo.processInfo.systemUptime * 1000) }
extension TapAction { var name: String { symbol } }
func localized(_ key: String) -> String { key }

private struct Demo: View {
    let time: Int
    let captions: [String]
    let dark: Bool
    static let timing = BeatTiming(pace: .normal, bluetoothDelay: BeatTiming.defaultDelay)
    static let confirm = timing.window(.undo).lowerBound + timing.slot / 2
    static let second = confirm + 1600
    static let length = second + timing.duration + 1200

    var body: some View {
        let cancel = time >= Self.second
        let t = cancel ? time - Self.second : time
        let chosen = !cancel && t >= Self.confirm
        let expired = cancel && t >= Self.timing.duration + Self.timing.confirmationDelay
        let sincePress = chosen ? t - Self.confirm : t
        let pressed = sincePress < 200
        let ripple = min(1, Double(sincePress) / 450)
        let color: Color = dark ? .white : .black
        let blue = BeatTint.standard.color
        let beat = Beat(start: 0, timing: Self.timing, armed: true, selection: chosen ? .undo : nil)
        let index: Int
        if expired { index = 5 }
        else if t < 700 { index = 0 }
        else if cancel { index = 4 }
        else if t < Self.timing.window(.undo).lowerBound { index = 1 }
        else if t < Self.confirm + 500 { index = 2 }
        else { index = 3 }

        return VStack(spacing: 18) {
            HStack(spacing: 24) {
                ZStack {
                    Capsule().stroke(blue.opacity(1 - ripple), lineWidth: 2)
                        .frame(width: 36 + ripple * 22, height: 56 + ripple * 22)
                    Capsule().fill(pressed ? blue : color.opacity(0.08))
                        .overlay(Capsule().strokeBorder(color.opacity(0.17), lineWidth: 1))
                        .frame(width: 34, height: 56)
                        .overlay(Image(systemName: "link").font(.system(size: 18, weight: .semibold))
                            .rotationEffect(.degrees(135)).foregroundStyle(pressed ? Color.white : color.opacity(0.8)))
                        .scaleEffect(pressed ? 0.91 : 1)
                }
                .frame(width: 58, height: 78)
                BeatDial(beat: beat, time: t).scaleEffect(2)
                    .frame(width: 224, height: 60)
                    .opacity(expired ? 0 : 1)
                    .overlay {
                        if expired {
                            Image(systemName: "xmark.circle").font(.system(size: 32, weight: .medium))
                                .foregroundStyle(color.opacity(0.52))
                        }
                    }
            }
            Text(verbatim: captions[index])
                .font(.system(size: 19, weight: .medium))
                .foregroundStyle(color.opacity(0.87))
                .lineLimit(1)
        }
        .frame(width: 470, height: 164)
        .background(dark ? Color(.sRGB, red: 13/255, green: 17/255, blue: 23/255) : .white)
        .environment(\.colorScheme, dark ? .dark : .light)
    }
}

@main struct ExportSelector {
    static func main() throws {
        _ = NSApplication.shared
        let args = CommandLine.arguments
        let captions = [
            "en": ["Press once to wake", "Wait for Undo", "Press again to confirm", "Undo  ⌘Z", "Let the highlights pass", "Cancelled · No shortcut sent"],
            "zh": ["按一下，唤醒", "等「撤销」亮起", "再按一下，确认", "撤销  ⌘Z", "不再按，等待结束", "已取消，未发送快捷键"],
            "zh-Hant": ["按一下喚醒", "等「還原」亮起", "再按一下確認", "還原  ⌘Z", "不再按，等候選單消失", "已取消，未送出快速鍵"],
            "ja": ["1 回押して呼び出す", "「取り消し」の点灯を待つ", "もう 1 回押して確定", "取り消し  ⌘Z", "押さずに待つ", "キャンセル · キー送信なし"],
            "ko": ["한 번 눌러 깨우기", "‘실행 취소’가 켜질 때까지 기다리기", "다시 눌러 확정", "실행 취소  ⌘Z", "누르지 않고 기다리기", "취소됨 · 단축키 전송 안 함"],
        ][args[1]]!
        for (i, time) in stride(from: 0, to: Demo.length, by: 20).enumerated() {
            try autoreleasepool {
                let view = Demo(time: time, captions: captions, dark: args[2] == "dark")
                let renderer = ImageRenderer(content: view)
                renderer.scale = 2
                let bitmap = NSBitmapImageRep(cgImage: renderer.cgImage!)
                let file = URL(fileURLWithPath: args[3]).appendingPathComponent("\(i).png")
                try bitmap.representation(using: .png, properties: [:])!.write(to: file)
            }
        }
    }
}
