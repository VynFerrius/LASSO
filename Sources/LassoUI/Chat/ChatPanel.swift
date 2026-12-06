import AppKit
import LassoSettings
import SwiftUI

/// What the chat panel's buttons do; supplied by the app coordinator.
public struct ChatActions {
    public var openSettings: () -> Void
    public var newCapture: () -> Void
    public var showHistory: () -> Void

    public init(openSettings: @escaping () -> Void, newCapture: @escaping () -> Void, showHistory: @escaping () -> Void) {
        self.openSettings = openSettings
        self.newCapture = newCapture
        self.showHistory = showHistory
    }
}

/// Floating glass chat. The input stays at the bottom (its position is
/// fixed); answers appear above it and the panel grows upwards.
@MainActor
public final class ChatPanel: GlassPanel, NSWindowDelegate {
    public static let width: CGFloat = 480
    public static let maxHeight: CGFloat = 600

    public let model: ChatViewModel
    public var onClosed: ((ChatPanel) -> Void)?
    private var bottom: CGFloat

    /// - Parameter bottomLeft: global position of the panel's bottom-left corner.
    public init(model: ChatViewModel, settings: SettingsStore, bottomLeft: CGPoint, actions: ChatActions) {
        self.model = model
        bottom = bottomLeft.y
        var fit: (CGFloat) -> Void = { _ in }
        var close: () -> Void = {}
        let root = ChatView(model: model, settings: settings, actions: actions,
                            onClose: { close() }, onHeightChange: { fit($0) })
        super.init(contentRect: CGRect(origin: bottomLeft, size: CGSize(width: Self.width, height: 96)), rootView: root)
        delegate = self
        fit = { [weak self] height in self?.fit(height: height) }
        close = { [weak self] in self?.close() }
    }

    private func fit(height: CGFloat) {
        let h = min(max(height.rounded(), 60), Self.maxHeight)
        guard abs(frame.height - h) > 0.5 else { return }
        setFrame(CGRect(x: frame.minX, y: bottom, width: Self.width, height: h), display: true)
        invalidateShadow()
    }

    public func windowDidMove(_ notification: Notification) {
        bottom = frame.minY
    }

    public func windowWillClose(_ notification: Notification) {
        model.stop()
        onClosed?(self)
    }
}
