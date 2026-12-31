// swift-tools-version: 6.2
import PackageDescription
let package = Package(
    name: "USBReplay",
    targets: [
        .target(name: "MicAudio", path: "Codec"),
        .target(name: "RemoteCore", dependencies: ["MicAudio"], path: "Core"),
        .target(name: "MenuApp", dependencies: ["RemoteCore"], path: "Menu",
            swiftSettings: [.defaultIsolation(MainActor.self)]),
        .testTarget(name: "USBTests", dependencies: ["RemoteCore", "MenuApp"], path: "Tests"),
    ]
)
