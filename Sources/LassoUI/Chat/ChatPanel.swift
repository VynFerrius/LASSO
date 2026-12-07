import AppKit
import LassoHistory
import LassoSettings
import SwiftUI

/// What the chat panel's buttons do; supplied by the app coordinator.
public struct ChatActions {
    public var openSettings: () -> Void
    public var newCapture: () -> Void
    /// A past capture was picked in the history list.
    public var openSession: (CaptureSession) -> Void

    public init(openSettings: @escaping () -> Void, newCapture: @escaping () -> Void,
                openSession: @escaping (CaptureSession) -> Void) {
        self.openSettings = openSettings
        self.newCapture = newCapture
        self.openSession = openSession
    }
}

/// What the panel shows: the chat for one capture, or the history list in
/// its place (same window, with a back button to the chat).
@MainActor
final class ChatPanelState: ObservableObject {
    @Published var model: ChatViewModel?
    @Published var showingHistory: Bool
    /// Last height of the chat, so the history opens at the same size.
    var chatHeight: CGFloat = 0

    init(model: ChatViewModel?, showingHistory: Bool) {
        self.model = model
        self.showingHistory = showingHistory || model == nil
    }
}

/// Floating glass panel. The input stays at the bottom (its position is
/// fixed); answers appear above it and the panel grows upwards.
@MainActor
public final class ChatPanel: GlassPanel, NSWindowDelegate {
    public static let width: CGFloat = 480
    public static let maxHeight: CGFloat = 600
    static let historyHeight: CGFloat = 460
    static let minHistoryHeight: CGFloat = 200

    let state: ChatPanelState
    public var onClosed: ((ChatPanel) -> Void)?
    private var bottom: CGFloat

    public var model: ChatViewModel? { state.model }

    /// - Parameters:
    ///   - model: the chat to show; `nil` opens straight on the history.
    ///   - bottomLeft: global position of the panel's bottom-left corner.
    public init(model: ChatViewModel?, settings: SettingsStore, history: HistoryStore,
                bottomLeft: CGPoint, actions: ChatActions, showingHistory: Bool = false) {
        state = ChatPanelState(model: model, showingHistory: showingHistory)
        bottom = bottomLeft.y
        var fit: (CGFloat) -> Void = { _ in }
        var close: () -> Void = {}
        let root = ChatPanelRoot(state: state, settings: settings, history: history, actions: actions,
                                 onClose: { close() }, onHeightChange: { fit($0) })
        super.init(contentRect: CGRect(origin: bottomLeft, size: CGSize(width: Self.width, height: 96)), rootView: root)
        delegate = self
        fit = { [weak self] height in self?.fit(height: height) }
        close = { [weak self] in self?.close() }
    }

    /// Replaces the conversation shown (e.g. one reopened from history).
    public func show(_ model: ChatViewModel) {
        state.model?.stop()
        state.model = model
        state.showingHistory = false
    }

    /// Swaps the chat for the history list inside this same panel.
    public func showHistory() {
        state.showingHistory = true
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
        state.model?.stop()
        onClosed?(self)
    }
}

/// Root view: chat or history, framed as one glass panel that reports its
/// height so the window can grow upwards from a fixed bottom edge.
struct ChatPanelRoot: View {
    @ObservedObject var state: ChatPanelState
    @ObservedObject var settings: SettingsStore
    let history: HistoryStore
    var actions: ChatActions
    var onClose: () -> Void
    var onHeightChange: (CGFloat) -> Void

    /// Same size as the chat it replaces (with room for a couple of rows
    /// when the chat is still just the input bar); a default size when
    /// opened from the menu with no chat.
    private var historyHeight: CGFloat {
        state.chatHeight > 0 ? max(state.chatHeight, ChatPanel.minHistoryHeight) : ChatPanel.historyHeight
    }

    var body: some View {
        Group {
            if state.showingHistory || state.model == nil {
                HistoryView(
                    history: history,
                    currentID: state.model?.id,
                    onOpen: actions.openSession,
                    onBack: state.model == nil ? nil : { state.showingHistory = false },
                    onClose: onClose
                )
                .frame(height: historyHeight)
                .transition(.opacity)
            } else if let model = state.model {
                ChatView(model: model, settings: settings, actions: actions,
                         onShowHistory: { state.showingHistory = true })
                    .id(ObjectIdentifier(model))
                    .transition(.opacity)
            }
        }
        .frame(width: ChatPanel.width)
        .glassEdge()
        .fixedSize(horizontal: false, vertical: true)
        .background(GeometryReader { proxy in
            Color.clear.preference(key: PanelHeightKey.self, value: proxy.size.height)
        })
        .onPreferenceChange(PanelHeightKey.self) { height in
            // SwiftUI delivers preference changes on the main thread.
            MainActor.assumeIsolated {
                if !state.showingHistory, state.model != nil { state.chatHeight = height }
                onHeightChange(height)
            }
        }
        .animation(.easeInOut(duration: 0.18), value: state.showingHistory)
    }
}

private struct PanelHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}
