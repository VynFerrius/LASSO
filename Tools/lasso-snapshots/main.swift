import AppKit
import LassoCapture
import LassoUI

// Usage: lasso-snapshots <output-dir>
// Renders UI views into off-screen windows (nothing appears on screen) and
// writes PNGs — used for the README and for visual checks.

let outDir = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? "docs", isDirectory: true)
try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

_ = NSApplication.shared
NSApp.setActivationPolicy(.prohibited)

@MainActor
func snapshot(_ view: NSView, name: String, appearance: NSAppearance.Name = .darkAqua) throws {
    let size = view.fittingSize.width > 10 ? view.fittingSize : NSSize(width: 480, height: 480)
    let window = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless], backing: .buffered, defer: false)
    window.appearance = NSAppearance(named: appearance)
    window.backgroundColor = .windowBackgroundColor
    window.contentView = view
    view.frame = NSRect(origin: .zero, size: size)
    view.layoutSubtreeIfNeeded()
    RunLoop.main.run(until: Date().addingTimeInterval(0.3))
    guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
    view.cacheDisplay(in: view.bounds, to: rep)
    try rep.representation(using: .png, properties: [:])?.write(to: outDir.appendingPathComponent(name))
    print("• \(name) \(Int(size.width))×\(Int(size.height))")
}

MainActor.assumeIsolated {
    do {
        let cg = try DemoCapturer.render(size: CGSize(width: 640, height: 400))
        let image = NSImage(cgImage: cg, size: NSSize(width: 320, height: 200))
        let png = ImageEncoding.png(from: cg) ?? Data()
        try snapshot(Snapshots.chat(image: image, png: png), name: "screenshot-chat.png")
        try snapshot(Snapshots.settings(), name: "screenshot-settings.png")
        try snapshot(Snapshots.history(png: png), name: "screenshot-history.png")
        try snapshot(Snapshots.permission(), name: "screenshot-permission.png")
    } catch {
        print("error: \(error)")
        exit(1)
    }
}
