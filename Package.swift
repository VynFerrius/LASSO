// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "LASSO",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "LASSO", targets: ["LASSO"]),
    ],
    targets: [
        .target(name: "LassoHotkey"),
        .target(name: "LassoSettings", dependencies: ["LassoHotkey"]),
        .target(name: "LassoCapture"),
        .target(name: "LassoOverlay"),
        .target(name: "LassoLLM", dependencies: ["LassoSettings"]),
        .target(name: "LassoHistory", dependencies: ["LassoLLM", "LassoSettings"]),
        .target(name: "LassoUI", dependencies: ["LassoSettings", "LassoHotkey", "LassoLLM", "LassoCapture", "LassoHistory"]),
        .executableTarget(
            name: "LASSO",
            dependencies: ["LassoHotkey", "LassoSettings", "LassoCapture", "LassoOverlay", "LassoLLM", "LassoHistory", "LassoUI"]
        ),
        // Generates the app icon (.icns) and logo PNGs from code.
        .executableTarget(
            name: "lasso-icon",
            dependencies: ["LassoUI"],
            path: "Tools/lasso-icon"
        ),
        // Renders UI screenshots off-screen for the README.
        .executableTarget(
            name: "lasso-snapshots",
            dependencies: ["LassoUI", "LassoCapture"],
            path: "Tools/lasso-snapshots"
        ),
        .testTarget(name: "LassoHotkeyTests", dependencies: ["LassoHotkey"]),
        .testTarget(name: "LassoCaptureTests", dependencies: ["LassoCapture"]),
        .testTarget(name: "LassoLLMTests", dependencies: ["LassoLLM", "LassoSettings"]),
        .testTarget(name: "LassoOverlayTests", dependencies: ["LassoOverlay"]),
        .testTarget(name: "LassoSettingsTests", dependencies: ["LassoSettings", "LassoHotkey"]),
        .testTarget(name: "LassoHistoryTests", dependencies: ["LassoHistory", "LassoLLM"]),
        .testTarget(name: "LassoUITests", dependencies: ["LassoUI", "LassoLLM", "LassoSettings"]),
    ]
)
