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
    static let dictate = timing.window(.dictate).lowerBound + timing.slot / 2
    static let recording = dictate + 900
    static let stop = recording + 1200
    static let reopen = stop + 1200
    static let send = reopen + timing.window(.send).lowerBound + timing.slot / 2
    static let length = send + 1400

    var body: some View {
        let second = time >= Self.reopen
        let t = second ? time - Self.reopen : time
        let lastPress = [0, Self.dictate, Self.stop, Self.reopen, Self.send].last { $0 <= time } ?? 0
        let sincePress = time - lastPress
        let pressed = sincePress < 200
        let ripple = min(1, Double(sincePress) / 450)
        let color: Color = dark ? .white : .black
        let blue = BeatTint.standard.color
        let selection: TapAction? = second ? (time >= Self.send ? .send : nil) : (time >= Self.dictate ? .dictate : nil)
        let beat = Beat(start: 0, timing: Self.timing, armed: true, selection: selection)
        let index = [Self.dictate, Self.recording, Self.stop, Self.reopen, Self.send].filter { time >= $0 }.count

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
                Group {
                    // A single press stops active dictation without opening the selector.
                    if (Self.recording..<Self.reopen).contains(time) {
                        Image(systemName: time < Self.stop ? "waveform" : "checkmark.circle")
                            .font(.system(size: 32, weight: .medium))
                            .foregroundStyle(blue)
                    } else {
                        BeatDial(beat: beat, time: t).scaleEffect(2)
                    }
                }
                .frame(width: 224, height: 60)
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
            "en": ["Press to wake", "Dictate  ⌃⌥D", "Press once to stop", "Dictation stopped", "Press to wake · Wait for Send", "Send  ↩"],
            "zh": ["按一下，唤醒", "听写  ⌃⌥D", "按一下，结束听写", "听写已结束", "按一下唤醒，等「发送」亮起", "发送  ↩"],
            "zh-Hant": ["按一下喚醒", "聽寫  ⌃⌥D", "按一下結束聽寫", "聽寫已結束", "按一下喚醒，等「送出」亮起", "送出  ↩"],
            "ja": ["1 回押して呼び出す", "音声入力  ⌃⌥D", "1 回押して終了", "音声入力を終了しました", "1 回押して「送信」が光るまで待つ", "送信  ↩"],
            "ko": ["한 번 눌러 깨우기", "받아쓰기  ⌃⌥D", "한 번 눌러 종료하기", "받아쓰기 종료", "한 번 누르고 ‘전송’이 켜질 때까지 기다리기", "전송  ↩"],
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
