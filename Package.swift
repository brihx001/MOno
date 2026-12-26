// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MOno",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "MOno",
            path: "Sources/MOno",
            swiftSettings: [.swiftLanguageMode(.v5)]
        )
    ]
)
