// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ClockWork",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "ClockWorkCore", targets: ["ClockWorkCore"]),
        .executable(name: "clockwork", targets: ["clockwork"]),
        .executable(name: "ClockWorkApp", targets: ["ClockWorkApp"]),
    ],
    targets: [
        .target(
            name: "ClockWorkCore",
            path: "Sources/ClockWorkCore"
        ),
        .executableTarget(
            name: "clockwork",
            dependencies: ["ClockWorkCore"],
            path: "Sources/clockwork-cli"
        ),
        .executableTarget(
            name: "ClockWorkApp",
            dependencies: ["ClockWorkCore"],
            path: "Sources/ClockWorkApp"
        ),
        .testTarget(
            name: "ClockWorkCoreTests",
            dependencies: ["ClockWorkCore"],
            path: "Tests/ClockWorkCoreTests"
        ),
    ]
)
