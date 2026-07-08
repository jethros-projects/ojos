// swift-tools-version: 5.10

import PackageDescription

let package = Package(
    name: "Ojos",
    platforms: [
        .macOS("15.0")
    ],
    products: [
        .executable(
            name: "Ojos",
            targets: ["Ojos"]
        )
    ],
    targets: [
        .executableTarget(
            name: "Ojos"
        )
    ]
)
