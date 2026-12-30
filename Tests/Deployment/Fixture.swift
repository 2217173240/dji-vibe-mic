import Darwin
import Foundation

// Give the staging copy its own audio client lifecycle. Never depend on
// whether someone is dictating into the installed app during verification.
@MainActor private var busyOnCheck = 0

@MainActor func fixtureInputBusy() -> Bool {
    guard busyOnCheck > 0 else { return false }
    busyOnCheck -= 1
    return busyOnCheck == 0
}

// Compiled only for verification. Use real, signed apps in a temporary
// directory. Fault injection replaces privileged operations and login items.
@MainActor func exerciseDeployment() throws {
    let fm = FileManager.default
    let root = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent()
    let lease = root.appendingPathComponent("test-lease")
    if CommandLine.arguments.count == 3 {
        let expected = pid_t(CommandLine.arguments[2]) ?? 0
        exit((UpdateLease.owner(at: lease) ?? 0) == expected ? 0 : 1)
    }
    func checkOwner(_ pid: pid_t) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: CommandLine.arguments[0])
        process.arguments = ["probe", String(pid)]
        try process.run()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { throw CocoaError(.fileReadCorruptFile) }
    }
    try UpdateLease.held(at: lease) { try checkOwner(getpid()) }
    try checkOwner(0)
    let previous = root.appendingPathComponent("fixture.noindex/dji-vibe-mic.app")
    let target = root.appendingPathComponent("example.noindex/dji-vibe-mic.app")
    let version = CommandLine.arguments[1]
    enum Failure: Error { case cancelled, unexpected }

    let command = "/bin/ruby /opt/homebrew/Library/Homebrew/brew.rb "
    for item in ["install", "upgrade", "reinstall", "cleanup", "bundle", "migrate"] {
        guard try !explicitRemoval(command + item + " --cask dji-vibe-mic") else { throw Failure.unexpected }
        guard shouldOpenDevice(command + item + " --cask dji-vibe-mic", environment: [:]) == (item == "install")
        else { throw Failure.unexpected }
    }
    for key in ["CI", "NONINTERACTIVE", "SSH_TTY", "SSH_CONNECTION"] {
        guard !shouldOpenDevice(command + "install --cask dji-vibe-mic", environment: [key: "1"])
        else { throw Failure.unexpected }
    }
    for item in ["uninstall", "rm", "remove"] {
        guard try explicitRemoval(command + item + " --cask dji-vibe-mic") else { throw Failure.unexpected }
        guard !shouldOpenDevice(command + item, environment: [:]) else { throw Failure.unexpected }
    }
    for bad in ["uninstall", command + "unknown uninstall", "/usr/bin/tool --uninstall", "install", command] {
        guard (try? explicitRemoval(bad)) == nil else { throw Failure.unexpected }
        guard !shouldOpenDevice(bad, environment: [:]) else { throw Failure.unexpected }
    }

    // Failed first install leaves no app. A failed upgrade restores the old
    // version byte-for-byte. Authorization denial on removal leaves it intact.
    func fail(_ version: String) throws { throw Failure.cancelled }
    var launches: [URL] = []
    func open(_ url: URL) { launches.append(url) }
    do {
        try install(target, version: version, onFreshInstall: open, applyDriver: fail)
        throw Failure.unexpected
    } catch Failure.cancelled {}
    guard !fm.fileExists(atPath: target.path), launches.isEmpty else { throw Failure.unexpected }
    try install(
        target, version: version, onFreshInstall: open,
        applyDriver: { _ in
            guard launches.isEmpty else { throw Failure.unexpected }
        })
    guard launches == [target], fm.fileExists(atPath: target.path) else { throw Failure.unexpected }
    try install(target, version: version, onFreshInstall: open, applyDriver: { _ in })
    guard launches == [target] else { throw Failure.unexpected }
    try fm.removeItem(at: target)
    try fm.copyItem(at: previous, to: target)
    // Block before shutdown and recheck immediately before the swap.
    for check in [1, 2] {
        busyOnCheck = check
        do {
            try install(target, version: version, applyDriver: fail)
            throw Failure.unexpected
        } catch where String(describing: error).hasPrefix("INPUT_BUSY:") {}
        guard busyOnCheck == 0, fm.contentsEqual(atPath: previous.path, andPath: target.path)
        else { throw Failure.unexpected }
    }
    busyOnCheck = 1
    do {
        try uninstall(target, removeInput: { throw Failure.unexpected }, unregister: { _ in })
        throw Failure.unexpected
    } catch where String(describing: error).hasPrefix("INPUT_BUSY:") {}
    guard busyOnCheck == 0, fm.contentsEqual(atPath: previous.path, andPath: target.path)
    else { throw Failure.unexpected }
    print("PASS: active input blocks removal and both upgrade stages")
    do { try install(target, version: version, applyDriver: fail); throw Failure.unexpected } catch Failure.cancelled
    {}
    guard fm.contentsEqual(atPath: previous.path, andPath: target.path) else { throw Failure.unexpected }
    try install(target, version: version, onFreshInstall: open, applyDriver: { _ in })
    guard !fm.contentsEqual(atPath: previous.path, andPath: target.path), launches == [target]
    else { throw Failure.unexpected }
    var loginRemoved = false
    do {
        try uninstall(target, removeInput: { throw Failure.cancelled }, unregister: { _ in loginRemoved = true })
        throw Failure.unexpected
    } catch Failure.cancelled {}
    guard !loginRemoved && fm.fileExists(atPath: target.path) else { throw Failure.unexpected }
    try uninstall(target, removeInput: {}, unregister: { _ in loginRemoved = true })
    guard loginRemoved, !fm.fileExists(atPath: target.path) else { throw Failure.unexpected }
    print("PASS: app deployment, first launch, rollback, uninstall and Homebrew operation selection")
}
