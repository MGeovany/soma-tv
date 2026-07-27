// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "SomaCore",
    platforms: [
        .macOS(.v13),
        .iOS(.v16),
    ],
    products: [
        .library(name: "SomaCore", targets: ["SomaCore"]),
    ],
    targets: [
        .target(name: "SomaCore"),
        .testTarget(name: "SomaCoreTests", dependencies: ["SomaCore"]),
    ]
)
