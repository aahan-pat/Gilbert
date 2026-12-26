// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Gilbert",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "Gilbert",
            dependencies: ["Overlay", "Prompt", "Assistant", "Selection", "Settings"],
            path: "Sources/App",
            resources: [.copy("Resources")]),
        .target(name: "Overlay"),
        .target(name: "Prompt"),
        .target(name: "Assistant"),
        .target(name: "Selection"),
        .target(name: "Settings", dependencies: ["Prompt"]),
        .testTarget(name: "OverlayTests", dependencies: ["Overlay"], path: "Tests/Overlay"),
        .testTarget(name: "PromptTests", dependencies: ["Prompt"], path: "Tests/Prompt"),
        .testTarget(name: "AssistantTests", dependencies: ["Assistant"], path: "Tests/Assistant"),
        .testTarget(name: "SelectionTests", dependencies: ["Selection"], path: "Tests/Selection"),
        .testTarget(name: "SettingsTests", dependencies: ["Settings"], path: "Tests/Settings"),
    ]
)
