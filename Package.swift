// swift-tools-version: 6.3
import PackageDescription

let package = Package(
    name: "Comilla",
    platforms: [.macOS("26.2")],
    targets: [
        .executableTarget(
            name: "Comilla",
            swiftSettings: [.defaultIsolation(MainActor.self)]
        ),
        .testTarget(name: "ComillaTests", dependencies: ["Comilla"])
    ]
)
