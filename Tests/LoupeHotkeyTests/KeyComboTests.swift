import Testing
import AppKit
import Carbon.HIToolbox
@testable import LoupeHotkey

@Suite struct KeyComboTests {
    @Test func defaultIsCommandShiftSpace() {
        #expect(KeyCombo.default.displayString == "⇧⌘Espacio")
        #expect(KeyCombo.default.isValid)
    }

    @Test func modifierOrderFollowsMacOS() {
        let all = UInt32(cmdKey | shiftKey | optionKey | controlKey)
        #expect(KeyCombo(keyCode: UInt32(kVK_ANSI_K), modifiers: all).displayString == "⌃⌥⇧⌘K")
    }

    @Test func requiresANonShiftModifier() {
        #expect(!KeyCombo(keyCode: UInt32(kVK_ANSI_A), modifiers: 0).isValid)
        #expect(!KeyCombo(keyCode: UInt32(kVK_ANSI_A), modifiers: UInt32(shiftKey)).isValid)
        #expect(KeyCombo(keyCode: UInt32(kVK_ANSI_A), modifiers: UInt32(controlKey)).isValid)
    }

    @Test func convertsCocoaModifierFlags() {
        let mods = KeyCombo.carbonModifiers(from: [.command, .option])
        #expect(mods == UInt32(cmdKey | optionKey))
    }

    @Test func roundTripsThroughCodable() throws {
        let combo = KeyCombo(keyCode: UInt32(kVK_F5), modifiers: UInt32(controlKey))
        let data = try JSONEncoder().encode(combo)
        #expect(try JSONDecoder().decode(KeyCombo.self, from: data) == combo)
        #expect(combo.displayString == "⌃F5")
    }
}
