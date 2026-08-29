// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "DevDex",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "DevDex",
            path: "Sources/DevDex"
        )
    ]
)
