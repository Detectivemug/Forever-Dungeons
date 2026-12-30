// swift-tools-version:5.9
// Lets the movement code be tested with `swift test`, without opening Xcode.
import PackageDescription

let package = Package(
    name: "StickFighterCore",
    targets: [
        .target(name: "Core", path: "Game/Core"),
        .testTarget(name: "CoreTests", dependencies: ["Core"], path: "Tests/CoreTests"),
    ]
)
