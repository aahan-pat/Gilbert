// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Gilbert",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "CursorOverlay", targets: ["CursorOverlay"]),
        .library(name: "PromptBox", targets: ["PromptBox"]),
        .library(name: "Assistant", targets: ["Assistant"]),
        .library(name: "SelectedText", targets: ["SelectedText"]),
    ],
    targets: [
        .target(name: "CursorOverlay"),
        .target(name: "PromptBox"),
        .target(name: "Assistant"),
        .target(name: "SelectedText"),
        .executableTarget(
            name: "CursorOverlayDemo",
            dependencies: ["CursorOverlay", "PromptBox", "Assistant", "SelectedText"],
            resources: [.copy("Resources")]),
        .testTarget(name: "CursorOverlayTests", dependencies: ["CursorOverlay"]),
        .testTarget(name: "AssistantTests", dependencies: ["Assistant"]),
        .testTarget(name: "PromptBoxTests", dependencies: ["PromptBox"]),
        .testTarget(name: "SelectedTextTests", dependencies: ["SelectedText"]),
    ]
)
