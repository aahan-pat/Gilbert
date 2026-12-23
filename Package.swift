// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Gilbert",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "CursorOverlay", targets: ["CursorOverlay"])
    ],
    targets: [
        .target(name: "CursorOverlay"),
        .executableTarget(
            name: "CursorOverlayDemo", dependencies: ["CursorOverlay"],
            resources: [.copy("Resources")]),
        .testTarget(name: "CursorOverlayTests", dependencies: ["CursorOverlay"]),
    ]
)
