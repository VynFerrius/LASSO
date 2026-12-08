import AppKit
import Combine
import LoupeCapture
import LoupeHistory
import LoupeHotkey
import LoupeLLM
import LoupeOverlay
import LoupeSettings
import LoupeUI

/// Wires the modules together: hotkey → overlay → capture → chat panel.
@MainActor
final class AppCoordinator: ObservableObject {
    let environment: AppEnvironment
    let settings: SettingsStore
    let history: HistoryStore
    @Published private(set) var hotkeyError: String?

    private let hotkeys = HotkeyCenter()
    private let overlay = SelectionOverlay()
    private let capturer: ScreenCapturer
    private var panel: ChatPanel?
    private var settingsWindow: NSWindow?
    private var permissionWindow: NSWindow?
    private var cancellables: Set<AnyCancellable> = []

    init(environment: AppEnvironment) {
        self.environment = environment
        let settings = SettingsStore.make(environment: environment, fallbackModelID: ModelCatalog.defaultModelID)
        self.settings = settings
        history = HistoryStore.make(
            environment: environment,
            bundleID: Bundle.main.bundleIdentifier ?? "io.github.loupe.Loupe",
            isEnabled: { [weak settings] in settings?.saveHistory ?? false }
        )
        // Demo mode renders a synthetic image: no Screen Recording needed.
        capturer = environment.isDemo ? DemoCapturer() : SCKCapturer()
    }

    func start() {
        hotkeys.onPress = { [weak self] in self?.beginCapture() }
        overlay.onDismissRequest = { [weak self] in self?.endSession() }
        settings.$hotkey
            .removeDuplicates()
            .sink { [weak self] combo in self?.registerHotkey(combo) }
            .store(in: &cancellables)
    }

    func stop() {
        endSession()
        hotkeys.invalidate()
    }

    /// Closes the chat panel and the held selection together.
    func endSession() {
        let open = panel
        panel = nil
        open?.close()
        overlay.dismiss()
    }

    private func registerHotkey(_ combo: KeyCombo) {
        do {
            try hotkeys.register(combo)
            hotkeyError = nil
        } catch {
            hotkeyError = error.localizedDescription
        }
    }

    // MARK: Capture flow

    func beginCapture() {
        // A new capture replaces the current one.
        if overlay.isHolding || panel != nil { endSession() }
        guard !overlay.isActive else { return }
        if !environment.isDemo && !ScreenPermission.isGranted {
            showPermission()
            return
        }
        overlay.begin { [weak self] selection in
            guard let self, let selection else { return }
            Task { await self.capture(selection) }
        }
    }

    private func capture(_ selection: Selection) async {
        let request = CaptureRequest(
            localRect: SelectionGeometry.displayLocalRect(selection.rect, screenFrame: selection.screenFrame),
            displayID: selection.displayID,
            scale: selection.backingScale
        )
        do {
            let cgImage = try await capturer.capture(request)
            guard let png = ImageEncoding.png(from: cgImage) else { overlay.dismiss(); return }
            let image = NSImage(cgImage: cgImage, size: selection.rect.size)
            showChat(image: image, png: png, beside: selection)
        } catch CaptureError.permissionDenied {
            overlay.dismiss()
            showPermission()
        } catch {
            overlay.dismiss()
            presentError(error)
        }
    }

    private func showChat(image: NSImage, png: Data, beside selection: Selection) {
        let model = makeChatModel(image: image, png: png)
        let screen = NSScreen.screens.first { $0.frame == selection.screenFrame } ?? NSScreen.main
        let visible = screen?.visibleFrame ?? selection.screenFrame
        // The input stays put at the bottom and answers grow upwards, so
        // place it for the fully grown size to never leave the screen.
        let full = CGSize(width: ChatPanel.width, height: ChatPanel.maxHeight)
        let origin = SelectionGeometry.bottomAnchoredOrigin(maxSize: full, beside: selection.rect, in: visible)
        present(model, at: origin)
    }

    private func makeChatModel(image: NSImage, png: Data, session: CaptureSession? = nil) -> ChatViewModel {
        let model = ChatViewModel(
            image: image, imagePNG: png, settings: settings,
            id: session?.id ?? UUID(), createdAt: session?.createdAt ?? Date(),
            messages: session?.messages ?? [], modelID: session?.modelID
        ) { [environment, settings] option in
            try Self.makeClient(for: option, environment: environment, settings: settings)
        }
        model.onTurnFinished = { [weak self] model in
            let session = CaptureSession(id: model.id, createdAt: model.createdAt, modelID: model.modelID, messages: model.messages)
            self?.history.record(session, imagePNG: model.imagePNG)
        }
        return model
    }

    private func present(_ model: ChatViewModel?, at bottomLeft: CGPoint, showingHistory: Bool = false) {
        let actions = ChatActions(
            openSettings: { [weak self] in self?.showSettings() },
            newCapture: { [weak self] in self?.beginCapture() },
            openSession: { [weak self] session in self?.reopen(session) }
        )
        let panel = ChatPanel(model: model, settings: settings, history: history, bottomLeft: bottomLeft,
                              actions: actions, showingHistory: showingHistory)
        panel.onClosed = { [weak self] closed in
            guard let self, self.panel === closed else { return }
            self.panel = nil
            self.overlay.dismiss()
        }
        self.panel = panel
        panel.present()
    }

    // MARK: History

    /// Shows the history inside the open panel, or opens a panel on it.
    func showHistory() {
        if let panel {
            panel.showHistory()
            panel.makeKeyAndOrderFront(nil)
            return
        }
        present(nil, at: centeredOrigin(), showingHistory: true)
    }

    /// Reopens a past capture's conversation in the same panel.
    func reopen(_ session: CaptureSession) {
        guard let png = history.imagePNG(for: session.id), let image = NSImage(data: png) else { return }
        let model = makeChatModel(image: image, png: png, session: session)
        // The selection on screen belongs to another capture now.
        overlay.dismiss()
        if let panel {
            panel.show(model)
        } else {
            present(model, at: centeredOrigin())
        }
    }

    private func centeredOrigin() -> CGPoint {
        let visible = (NSScreen.main ?? NSScreen.screens[0]).visibleFrame
        return CGPoint(x: visible.midX - ChatPanel.width / 2,
                       y: max(visible.minY, visible.midY - ChatPanel.maxHeight / 2))
    }

    static func makeClient(for option: ModelOption, environment: AppEnvironment, settings: SettingsStore) throws -> LLMClient {
        if environment.isDemo { return MockClient() }
        guard let key = settings.apiKey(for: option.provider) else {
            throw LLMError.missingAPIKey(option.provider)
        }
        switch option.provider {
        case .anthropic: return AnthropicClient(apiKey: key)
        case .openai: return OpenAIClient(apiKey: key)
        }
    }

    // MARK: Windows

    func showSettings() {
        if settingsWindow == nil {
            let view = SettingsHost(coordinator: self)
            settingsWindow = WindowFactory.window(title: "Ajustes de \(environment.displayName)", content: view)
        }
        // While a selection is held on screen, keep Settings above it.
        settingsWindow?.level = overlay.isActive
            ? NSWindow.Level(rawValue: NSWindow.Level.screenSaver.rawValue + 2)
            : .normal
        settingsWindow.map(WindowFactory.present)
    }

    /// Pause the global hotkey while the recorder listens for a new one.
    func setRecording(_ recording: Bool) {
        if recording { hotkeys.unregister() } else { registerHotkey(settings.hotkey) }
    }

    func showPermission() {
        permissionWindow?.close()
        let alreadyAsked = settings.hasExplainedScreenPermission
        let view = PermissionView(
            alreadyAsked: alreadyAsked,
            onContinue: { [weak self] in
                self?.settings.hasExplainedScreenPermission = true
                self?.permissionWindow?.close()
                ScreenPermission.request()
            },
            onOpenSettings: { [weak self] in
                self?.settings.hasExplainedScreenPermission = true
                ScreenPermission.openSystemSettings()
                self?.permissionWindow?.close()
            },
            onCancel: { [weak self] in self?.permissionWindow?.close() }
        )
        let window = WindowFactory.window(title: "Permiso de Grabación de pantalla", content: view)
        permissionWindow = window
        WindowFactory.present(window)
    }

    private func presentError(_ error: Error) {
        let alert = NSAlert()
        alert.messageText = "No se pudo capturar la región"
        alert.informativeText = error.localizedDescription
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }
}

import SwiftUI

/// Re-renders Settings when the hotkey error changes.
private struct SettingsHost: View {
    @ObservedObject var coordinator: AppCoordinator

    var body: some View {
        SettingsView(settings: coordinator.settings, hotkeyError: coordinator.hotkeyError,
                     onClearHistory: { coordinator.history.deleteAll() }) { recording in
            coordinator.setRecording(recording)
        }
    }
}
