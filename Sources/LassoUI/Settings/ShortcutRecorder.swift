import AppKit
import Carbon.HIToolbox
import LassoHotkey
import SwiftUI

/// Click, then press the new shortcut. Esc cancels.
public struct ShortcutRecorder: View {
    @Binding var combo: KeyCombo
    /// Called when recording starts/stops so the global hotkey can be paused.
    var onRecordingChange: (Bool) -> Void

    @State private var isRecording = false
    @State private var hint: String?
    @State private var monitor: Any?

    public init(combo: Binding<KeyCombo>, onRecordingChange: @escaping (Bool) -> Void = { _ in }) {
        _combo = combo
        self.onRecordingChange = onRecordingChange
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Button(action: toggle) {
                Text(isRecording ? "Pulsa el atajo…" : combo.displayString)
                    .font(.system(.body, design: .rounded).weight(.medium))
                    .frame(minWidth: 150)
            }
            .buttonStyle(.bordered)
            .tint(isRecording ? .accentColor : nil)
            if let hint {
                Text(hint).font(.caption).foregroundStyle(.secondary)
            }
        }
        .onDisappear(perform: stop)
    }

    private func toggle() {
        isRecording ? stop() : start()
    }

    private func start() {
        isRecording = true
        hint = "Esc para cancelar"
        onRecordingChange(true)
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode == UInt16(kVK_Escape) {
                stop()
                return nil
            }
            guard let new = KeyCombo(event: event) else { return event }
            if new.isValid {
                combo = new
                stop()
            } else {
                hint = "Incluye ⌘, ⌥ o ⌃"
            }
            return nil
        }
    }

    private func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        if isRecording { onRecordingChange(false) }
        isRecording = false
        hint = nil
    }
}
