let wKeyCode: Int64 = 13
let fKeyCode: Int64 = 3
let hKeyCode: Int64 = 4
let aKeyCode: Int64 = 0
let sKeyCode: Int64 = 1
let deleteKeyCode: Int64 = 51

/// The characters keys type with Cmd held, so the tests don't depend on the Mac's own layout; the key codes above, and qKeyCode, are named by
/// the US one.
enum SwitcherFakeKeyboardLayout {
    case us
    case azerty

    func getCommandCharacter(keyCode: Int64) -> String {
        return characters[keyCode] ?? ""
    }

    /// [key code] -> character
    private var characters: [Int64: String] {
        switch self {
        case .us: return [0: "a", 1: "s", 3: "f", 4: "h", 6: "z", 12: "q", 13: "w"]
        case .azerty: return [0: "q", 1: "s", 3: "f", 4: "h", 6: "w", 12: "a", 13: "z"]
        }
    }
}
