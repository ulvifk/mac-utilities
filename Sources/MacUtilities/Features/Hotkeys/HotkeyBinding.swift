import Foundation

/// One entry of hotkeys.json. The key is nil until it is recorded; such a binding never fires.
struct HotkeyBinding: Identifiable, Codable {
    let id = UUID() // tells the bindings apart while the app runs, so a row keeps its binding as others come and go; not in the file
    var key: KeyCombo?
    var action: HotkeyAction

    private enum CodingKeys: CodingKey {
        case key
        case action
    }
}

extension HotkeyBinding: Equatable {
    /// Whether both say the same in the file.
    static func == (one: HotkeyBinding, other: HotkeyBinding) -> Bool {
        if one.key != other.key { return false }
        return one.action == other.action
    }
}
