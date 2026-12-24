// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Gilbert",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "CursorOverlay", targets: ["CursorOverlay"]),
        .library(name: "PromptBox", targets: ["PromptBox"]),
        .library(name: "Assistant", targets: ["Assistant"]),
    ],
    targets: [
        .target(name: "CursorOverlay"),
        .target(name: "PromptBox"),
        .target(name: "Assistant"),
        .executableTarget(
            name: "CursorOverlayDemo", dependencies: ["CursorOverlay", "PromptBox", "Assistant"],
            resources: [.copy("Resources")]),
        .testTarget(name: "CursorOverlayTests", dependencies: ["CursorOverlay"]),
        .testTarget(name: "AssistantTests", dependencies: ["Assistant"]),
        .testTarget(name: "PromptBoxTests", dependencies: ["PromptBox"]),
    ]
)
