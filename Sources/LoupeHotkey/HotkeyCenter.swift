import Carbon.HIToolbox
import Foundation

public enum HotkeyError: LocalizedError, Equatable {
    case invalidCombo
    case alreadyInUse
    case registrationFailed(OSStatus)

    public var errorDescription: String? {
        switch self {
        case .invalidCombo: "El atajo necesita al menos ⌘, ⌥ o ⌃."
        case .alreadyInUse: "Ese atajo ya lo usa otra app o el sistema."
        case .registrationFailed(let status): "No se pudo registrar el atajo (\(status))."
        }
    }
}

/// Registers one system-wide shortcut through Carbon's `RegisterEventHotKey`.
/// Unlike a global NSEvent monitor this needs no Accessibility permission and
/// works whichever app is frontmost.
@MainActor
public final class HotkeyCenter {
    public var onPress: (() -> Void)?
    public private(set) var registered: KeyCombo?

    private var hotKeyRef: EventHotKeyRef?
    private var handlerRef: EventHandlerRef?
    private static let signature: OSType = 0x4C4F_5550 // 'LOUP'

    public init() {}

    public func register(_ combo: KeyCombo) throws {
        guard combo.isValid else { throw HotkeyError.invalidCombo }
        try installHandlerIfNeeded()
        unregister()
        var ref: EventHotKeyRef?
        let id = EventHotKeyID(signature: Self.signature, id: 1)
        let status = RegisterEventHotKey(combo.keyCode, combo.modifiers, id, GetApplicationEventTarget(), 0, &ref)
        switch status {
        case noErr:
            hotKeyRef = ref
            registered = combo
        case OSStatus(eventHotKeyExistsErr):
            throw HotkeyError.alreadyInUse
        default:
            throw HotkeyError.registrationFailed(status)
        }
    }

    public func unregister() {
        if let hotKeyRef { UnregisterEventHotKey(hotKeyRef) }
        hotKeyRef = nil
        registered = nil
    }

    /// Removes the hotkey and the Carbon event handler.
    public func invalidate() {
        unregister()
        if let handlerRef { RemoveEventHandler(handlerRef) }
        handlerRef = nil
    }

    private func installHandlerIfNeeded() throws {
        guard handlerRef == nil else { return }
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let context = Unmanaged.passUnretained(self).toOpaque()
        let status = InstallEventHandler(GetApplicationEventTarget(), { _, event, userData in
            guard let event, let userData else { return OSStatus(eventNotHandledErr) }
            var hotKeyID = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                              nil, MemoryLayout<EventHotKeyID>.size, nil, &hotKeyID)
            guard hotKeyID.signature == HotkeyCenter.signature else { return OSStatus(eventNotHandledErr) }
            let center = Unmanaged<HotkeyCenter>.fromOpaque(userData).takeUnretainedValue()
            DispatchQueue.main.async { MainActor.assumeIsolated { center.onPress?() } }
            return noErr
        }, 1, &spec, context, &handlerRef)
        guard status == noErr else { throw HotkeyError.registrationFailed(status) }
    }
}
