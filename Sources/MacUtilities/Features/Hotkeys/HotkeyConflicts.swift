private let spaceKeyCode: UInt16 = 49
private let threeKeyCode: UInt16 = 20
private let fourKeyCode: UInt16 = 21
private let fiveKeyCode: UInt16 = 23

/// [combo] -> what macOS uses it for. Cmd+Tab is listed whether or not the App Switcher is on, since both claim it.
private let reservedCombos: [(combo: KeyCombo, use: String)] = [
    (KeyCombo(keyCode: spaceKeyCode, modifiers: [.command]), "Spotlight"),
    (KeyCombo(keyCode: UInt16(tabKeyCode), modifiers: [.command]), "app switching"),
    (KeyCombo(keyCode: UInt16(tabKeyCode), modifiers: [.command, .shift]), "app switching"),
    (KeyCombo(keyCode: UInt16(escapeKeyCode), modifiers: [.command, .option]), "Force Quit"),
    (KeyCombo(keyCode: UInt16(qKeyCode), modifiers: [.command, .control]), "locking the screen"),
    (KeyCombo(keyCode: threeKeyCode, modifiers: [.command, .shift]), "screenshots"),
    (KeyCombo(keyCode: fourKeyCode, modifiers: [.command, .shift]), "screenshots"),
    (KeyCombo(keyCode: fiveKeyCode, modifiers: [.command, .shift]), "screenshots"),
    (KeyCombo(keyCode: UInt16(upArrowKeyCode), modifiers: [.control]), "Mission Control"),
    (KeyCombo(keyCode: UInt16(downArrowKeyCode), modifiers: [.control]), "Mission Control"),
    (KeyCombo(keyCode: UInt16(leftArrowKeyCode), modifiers: [.control]), "Mission Control"),
    (KeyCombo(keyCode: UInt16(rightArrowKeyCode), modifiers: [.control]), "Mission Control"),
]

/// Why this one of the bindings should get another key, or nil when its key is free.
func getConflictWarning(for binding: HotkeyBinding, among bindings: [HotkeyBinding]) -> String? {
    guard let key = binding.key else { return nil }

    if let reserved = reservedCombos.first(where: { $0.combo == key }) {
        return "macOS uses \(key.symbols) for \(reserved.use)"
    }
    if isTakenByAppSwitcher(key) {
        return "The App Switcher takes \(key.symbols) while it is on"
    }

    for other in bindings {
        if other.id == binding.id { continue }
        if other.key != key { continue }
        return "Same shortcut as another hotkey"
    }

    return nil
}

/// The App Switcher opens on Cmd with Tab or grave whatever other modifiers are held, and it sees every key press before the hotkeys do.
private func isTakenByAppSwitcher(_ key: KeyCombo) -> Bool {
    if !key.modifiers.contains(.command) { return false }
    if key.keyCode == tabKeyCode { return true }
    return key.keyCode == graveKeyCode
}
