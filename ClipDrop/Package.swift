// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "ClipDrop",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .library(name: "ClipDrop", targets: ["ClipDrop"])
    ],
    dependencies: [
        // Auto-update framework
        .package(url: "https://github.com/sparkle-project/Sparkle", from: "2.0.0"),

        // Global keyboard shortcuts
        .package(url: "https://github.com/sindresorhus/KeyboardShortcuts", from: "1.0.0"),

        // Google Drive integration (requires manual setup):
        // .package(url: "https://github.com/nicklama/google-api-swift-client", branch: "main"),
        // .package(url: "https://github.com/nicklama/GTMAppAuth", branch: "main"),
    ],
    targets: [
        .target(
            name: "ClipDrop",
            dependencies: [
                "Sparkle",
                "KeyboardShortcuts",
            ],
            path: "ClipDrop"
        ),
        .testTarget(
            name: "ClipDropTests",
            dependencies: ["ClipDrop"],
            path: "ClipDropTests"
        ),
    ]
)
