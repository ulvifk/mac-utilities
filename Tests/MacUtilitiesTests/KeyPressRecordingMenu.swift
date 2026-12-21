import AppKit

/// A main menu that takes every key press with Cmd held that reaches it and remembers that one did.
final class KeyPressRecordingMenu: NSMenu {
    private(set) var didReceiveKeyPress = false

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        didReceiveKeyPress = true
        return true
    }
}
