// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Hlasitost",
    platforms: [.macOS(.v15)],
    products: [.executable(name: "Hlasitost", targets: ["Hlasitost"])],
    targets: [
        .target(name: "AudioBridge", publicHeadersPath: "include", cSettings: [.unsafeFlags(["-fobjc-arc"])], linkerSettings: [.linkedFramework("CoreAudio"), .linkedFramework("Foundation")]),
        .executableTarget(name: "Hlasitost", dependencies: ["AudioBridge"], swiftSettings: [.swiftLanguageMode(.v5)]),
        .testTarget(name: "AudioBridgeTests", dependencies: ["AudioBridge"]),
        .testTarget(name: "MixerModelTests", dependencies: ["Hlasitost"], swiftSettings: [.swiftLanguageMode(.v5)])
    ]
)
