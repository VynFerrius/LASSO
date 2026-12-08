// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "Loupe",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "Loupe", targets: ["Loupe"]),
    ],
    targets: [
        .target(name: "LoupeHotkey"),
        .target(name: "LoupeSettings", dependencies: ["LoupeHotkey"]),
        .target(name: "LoupeCapture"),
        .target(name: "LoupeOverlay"),
        .target(name: "LoupeLLM", dependencies: ["LoupeSettings"]),
        .target(name: "LoupeHistory", dependencies: ["LoupeLLM", "LoupeSettings"]),
        .target(name: "LoupeUI", dependencies: ["LoupeSettings", "LoupeHotkey", "LoupeLLM", "LoupeCapture", "LoupeHistory"]),
        .executableTarget(
            name: "Loupe",
            dependencies: ["LoupeHotkey", "LoupeSettings", "LoupeCapture", "LoupeOverlay", "LoupeLLM", "LoupeHistory", "LoupeUI"]
        ),
        // Generates the app icon (.icns) and logo PNGs from code.
        .executableTarget(
            name: "loupe-icon",
            dependencies: ["LoupeUI"],
            path: "Tools/loupe-icon"
        ),
        // Renders UI screenshots off-screen for the README.
        .executableTarget(
            name: "loupe-snapshots",
            dependencies: ["LoupeUI", "LoupeCapture"],
            path: "Tools/loupe-snapshots"
        ),
        .testTarget(name: "LoupeHotkeyTests", dependencies: ["LoupeHotkey"]),
        .testTarget(name: "LoupeCaptureTests", dependencies: ["LoupeCapture"]),
        .testTarget(name: "LoupeLLMTests", dependencies: ["LoupeLLM", "LoupeSettings"]),
        .testTarget(name: "LoupeOverlayTests", dependencies: ["LoupeOverlay"]),
        .testTarget(name: "LoupeSettingsTests", dependencies: ["LoupeSettings", "LoupeHotkey"]),
        .testTarget(name: "LoupeHistoryTests", dependencies: ["LoupeHistory", "LoupeLLM"]),
        .testTarget(name: "LoupeUITests", dependencies: ["LoupeUI", "LoupeLLM", "LoupeSettings"]),
    ]
)
