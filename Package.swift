// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "Ojos",
    platforms: [.macOS(.v15)],
    targets: [
        .target(name: "OjosCore"),
        .executableTarget(name: "Ojos", dependencies: ["OjosCore"]),
        .testTarget(name: "OjosCoreTests", dependencies: ["OjosCore"], resources: [.process("Fixtures")])
    ],
    swiftLanguageModes: [.v6]
)
