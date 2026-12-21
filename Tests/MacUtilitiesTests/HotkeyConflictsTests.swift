import Testing
@testable import MacUtilities

private let modifiersBesideCommand: [Set<ModifierKey>] = [[], [.shift], [.option], [.control], [.control, .option, .shift]]

/// On the main actor, where naming a key by the keyboard layout must run.
@MainActor
struct HotkeyConflictsTests {
    @Test(arguments: [tabKeyCode, graveKeyCode], modifiersBesideCommand)
    func everyCommandComboWithTabOrGraveIsTaken(keyCode: Int64, otherModifiers: Set<ModifierKey>) {
        let combo = KeyCombo(keyCode: UInt16(keyCode), modifiers: otherModifiers.union([.command]))

        #expect(getWarning(for: combo) != nil, "\(combo.symbols) never fires while the App Switcher is on, and nothing says so")
    }

    @Test(arguments: [tabKeyCode, graveKeyCode], modifiersBesideCommand)
    func tabAndGraveAreFreeWithoutCommand(keyCode: Int64, otherModifiers: Set<ModifierKey>) {
        #expect(getWarning(for: KeyCombo(keyCode: UInt16(keyCode), modifiers: otherModifiers)) == nil)
    }

    @Test
    func theWarningNamesWhoTakesTheCombo() {
        #expect(getWarning(for: KeyCombo(keyCode: UInt16(tabKeyCode), modifiers: [.command])) == "macOS uses ⌘⇥ for app switching")
        #expect(getWarning(for: KeyCombo(keyCode: UInt16(tabKeyCode), modifiers: [.option, .command])) == "The App Switcher takes ⌥⌘⇥ while it is on")
    }

    @Test
    func bindingsOnTheSameKeyWarnOnBothRows() {
        let first = buildBinding(key: KeyCombo(keyCode: 17, modifiers: [.command]))
        let second = buildBinding(key: KeyCombo(keyCode: 17, modifiers: [.command]))
        let other = buildBinding(key: KeyCombo(keyCode: 17, modifiers: [.option]))
        let unrecorded = buildBinding(key: nil)
        let bindings = [first, second, other, unrecorded, buildBinding(key: nil)]

        #expect(getConflictWarning(for: first, among: bindings) == "Same shortcut as another hotkey")
        #expect(getConflictWarning(for: second, among: bindings) == "Same shortcut as another hotkey")
        #expect(getConflictWarning(for: other, among: bindings) == nil)
        #expect(getConflictWarning(for: unrecorded, among: bindings) == nil)
    }

    private func getWarning(for combo: KeyCombo) -> String? {
        let binding = buildBinding(key: combo)

        return getConflictWarning(for: binding, among: [binding])
    }

    private func buildBinding(key: KeyCombo?) -> HotkeyBinding {
        return HotkeyBinding(key: key, action: HotkeyAction(type: .toggleKeepAwake, target: ""))
    }
}
