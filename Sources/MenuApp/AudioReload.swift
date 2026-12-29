import CoreAudio
import Foundation

/// Explicit user action only. No daemon, privileged helper or stored credentials.
nonisolated enum AudioReload {
    enum Result { case busy, requested, cancelled, failed }

    static func idle(_ activity: [Bool?]) -> Bool {
        !activity.isEmpty && activity.allSatisfy { $0 == false }
    }

    static func request(prompt: String) async -> Result {
        guard let devices = try? AudioHardwareSystem.shared.devices,
              idle(devices.map { try? $0.isRunningInAProcess }) else { return .busy }
        // A literal command. Only the authorization prompt is localized, passed
        // as data outside the script. Never retry on denial or on timeout.
        let script = """
        on run argv
            try
                do shell script "/usr/bin/killall -u _coreaudiod -TERM coreaudiod" with prompt (item 1 of argv) with administrator privileges
            on error number -128
                return "cancelled"
            end try
        end run
        """
        return await withCheckedContinuation { reply in
            let process = Process()
            let output = Pipe()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
            process.arguments = ["-e", script, prompt]
            process.standardInput = FileHandle.nullDevice
            process.standardOutput = output
            process.standardError = FileHandle.nullDevice
            process.terminationHandler = { job in
                guard job.terminationStatus == 0 else { reply.resume(returning: .failed); return }
                let message = output.fileHandleForReading.readDataToEndOfFile()
                reply.resume(returning: message.starts(with: "cancelled".utf8) ? .cancelled : .requested)
            }
            do { try process.run() } catch { reply.resume(returning: .failed) }
        }
    }
}
