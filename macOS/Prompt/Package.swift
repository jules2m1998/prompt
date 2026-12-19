// swift-tools-version: 6.0
import PackageDescription

// Provisional minimum: macOS 14 for Observation. Voice features and the
// on-device model will be isolated behind availability checks.
let package = Package(
    name: "Prompt",
    defaultLocalization: "en",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "PromptCore"),
        .executableTarget(
            name: "Prompt",
            dependencies: ["PromptCore"],
            resources: [.process("Resources")]
        ),
        .testTarget(
            name: "PromptCoreTests",
            dependencies: ["PromptCore"],
            resources: [.copy("Fixtures")]
        ),
    ],
    swiftLanguageModes: [.v5]
)
