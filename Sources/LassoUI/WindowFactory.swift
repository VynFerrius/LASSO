import AppKit
import SwiftUI

/// Small helper for the app's plain (non-panel) windows.
@MainActor
public enum WindowFactory {
    public static func window<Content: View>(title: String, content: Content) -> NSWindow {
        let window = NSWindow(contentViewController: NSHostingController(rootView: content))
        window.title = title
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.center()
        return window
    }

    /// Brings a window to the front of an accessory (menu bar) app.
    public static func present(_ window: NSWindow) {
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
    }
}
