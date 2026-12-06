import AppKit
import LassoSettings
import SwiftUI

/// Floating window shown next to the selection.
@MainActor
public final class ChatPanel: NSPanel, NSWindowDelegate {
    public static let defaultSize = CGSize(width: 420, height: 540)

    public let model: ChatViewModel
    public var onClosed: ((ChatPanel) -> Void)?

    public init(model: ChatViewModel, settings: SettingsStore, origin: CGPoint, onOpenSettings: @escaping () -> Void) {
        self.model = model
        super.init(
            contentRect: CGRect(origin: origin, size: Self.defaultSize),
            styleMask: [.titled, .closable, .resizable, .fullSizeContentView],
            backing: .buffered, defer: false
        )
        title = "LASSO"
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        standardWindowButton(.closeButton)?.isHidden = true
        standardWindowButton(.miniaturizeButton)?.isHidden = true
        standardWindowButton(.zoomButton)?.isHidden = true
        isMovableByWindowBackground = true
        level = .floating
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        collectionBehavior = [.fullScreenAuxiliary, .moveToActiveSpace]
        delegate = self
        let root = ChatView(model: model, settings: settings, onOpenSettings: onOpenSettings) { [weak self] in
            self?.close()
        }
        contentViewController = NSHostingController(rootView: root)
        setContentSize(Self.defaultSize)
        setFrameOrigin(origin)
    }

    override public var canBecomeKey: Bool { true }

    override public func cancelOperation(_ sender: Any?) {
        close()
    }

    public func windowWillClose(_ notification: Notification) {
        model.stop()
        onClosed?(self)
    }
}
