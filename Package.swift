// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "LivingTTS",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(
            name: "LivingTTS",
            targets: ["LivingTTS"]
        )
    ],
    targets: [
        .executableTarget(
            name: "LivingTTS",
            path: "Sources/LivingTTS"
        ),
        .testTarget(
            name: "LivingTTSTests",
            dependencies: ["LivingTTS"],
            path: "Tests/LivingTTSTests"
        )
    ]
)
