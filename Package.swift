// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "HumanEntertainer",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(name: "HumanEntertainer"),
        .testTarget(name: "HumanEntertainerTests", dependencies: ["HumanEntertainer"]),
    ]
)
