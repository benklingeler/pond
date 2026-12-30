// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Pond",
    platforms: [.macOS(.v15)],
    targets: [
        .executableTarget(
            name: "Pond",
            swiftSettings: [.defaultIsolation(MainActor.self)]
        )
    ]
)
