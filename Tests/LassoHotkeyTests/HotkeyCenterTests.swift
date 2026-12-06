import Testing
import Carbon.HIToolbox
@testable import LassoHotkey

@MainActor
@Suite struct HotkeyCenterTests {
    @Test func rejectsCombosWithoutAModifier() {
        let center = HotkeyCenter()
        #expect(throws: HotkeyError.invalidCombo) {
            try center.register(KeyCombo(keyCode: UInt32(kVK_ANSI_A), modifiers: UInt32(shiftKey)))
        }
        #expect(center.registered == nil)
    }

    /// Registration is process-local and released on invalidate(); an
    /// unusual combo avoids clashing with anything on the machine.
    @Test func registersAndUnregisters() throws {
        let center = HotkeyCenter()
        let combo = KeyCombo(keyCode: UInt32(kVK_F19), modifiers: UInt32(cmdKey | optionKey | controlKey | shiftKey))
        try center.register(combo)
        #expect(center.registered == combo)
        center.unregister()
        #expect(center.registered == nil)
        center.invalidate()
    }
}
