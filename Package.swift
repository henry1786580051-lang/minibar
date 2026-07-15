// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Minibar",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "MinibarCore", targets: ["MinibarCore"]),
        .executable(name: "minibar-fetch", targets: ["MinibarAgent"]),
    ],
    targets: [
        .target(name: "MinibarCore", path: "Sources/MinibarCore"),
        .executableTarget(
            name: "MinibarAgent",
            dependencies: ["MinibarCore"],
            path: "Sources/MinibarAgent"
        ),
        .testTarget(
            name: "MinibarCoreTests",
            dependencies: ["MinibarCore"],
            path: "Tests/MinibarCoreTests"
        ),
    ],
    swiftLanguageModes: [.v5]
)
