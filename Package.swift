// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Gilbert",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "Gilbert",
            dependencies: ["CursorOverlay", "PromptBox", "Assistant", "SelectedText", "SettingsMenu"],
            resources: [.copy("Resources")]),
        .target(name: "CursorOverlay"),
        .target(name: "PromptBox"),
        .target(name: "Assistant"),
        .target(name: "SelectedText"),
        .target(name: "SettingsMenu", dependencies: ["PromptBox"]),
        .testTarget(name: "CursorOverlayTests", dependencies: ["CursorOverlay"]),
        .testTarget(name: "PromptBoxTests", dependencies: ["PromptBox"]),
        .testTarget(name: "AssistantTests", dependencies: ["Assistant"]),
        .testTarget(name: "SelectedTextTests", dependencies: ["SelectedText"]),
        .testTarget(name: "SettingsMenuTests", dependencies: ["SettingsMenu"]),
    ]
)
