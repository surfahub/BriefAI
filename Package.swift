// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "BriefAI",
    platforms: [.macOS(.v26)],
    products: [
        .executable(name: "BriefAI", targets: ["BriefAI"]),
        .executable(name: "BriefProbe", targets: ["BriefProbe"])
    ],
    targets: [
        .target(name: "BriefCore"),
        .executableTarget(name: "BriefAI", dependencies: ["BriefCore"]),
        .executableTarget(name: "BriefProbe", dependencies: ["BriefCore"]),
        .testTarget(name: "BriefCoreTests", dependencies: ["BriefCore"])
    ]
)
