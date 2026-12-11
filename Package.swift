// swift-tools-version: 6.4
import PackageDescription

let v5: [SwiftSetting] = [.swiftLanguageMode(.v5)]

let package = Package(
    name: "CmdK",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "CmdK", targets: ["CmdK"]),
        .executable(name: "cmdk-dump", targets: ["cmdk-dump"]),
    ],
    targets: [
        .target(name: "CmdKCore", swiftSettings: v5),
        .target(name: "CmdKSystem", dependencies: ["CmdKCore"], swiftSettings: v5),
        .executableTarget(name: "cmdk-dump", dependencies: ["CmdKSystem"], swiftSettings: v5),
        .executableTarget(name: "CmdK", dependencies: ["CmdKSystem"], swiftSettings: v5),
        .testTarget(name: "CmdKCoreTests", dependencies: ["CmdKCore"], swiftSettings: v5),
    ]
)
