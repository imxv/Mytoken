// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "MytokenBar",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "MytokenBar",
            path: "Sources/MytokenBar"
        )
    ]
)
