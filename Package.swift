// swift-tools-version: 6.3
import PackageDescription

let package = Package(
    name: "SilentPrompt",
    platforms: [.macOS(.v15)],
    targets: [
        .executableTarget(
            name: "SilentPrompt",
            swiftSettings: [.defaultIsolation(MainActor.self)]
        ),
        .testTarget(name: "SilentPromptTests", dependencies: ["SilentPrompt"])
    ]
)
