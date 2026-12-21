import CoreGraphics
import Testing
@testable import MacUtilities

struct SwitcherShortcutTests {
    struct Press: CustomTestStringConvertible, Sendable {
        let name: String
        let keyCode: Int64
        let flags: CGEventFlags
        let expected: SwitcherShortcut?

        var testDescription: String { name }
    }

    static let presses = [
        Press(name: "cmd-tab", keyCode: tabKeyCode, flags: .maskCommand, expected: .switchApps(backward: false)),
        Press(name: "cmd-shift-tab", keyCode: tabKeyCode, flags: [.maskCommand, .maskShift], expected: .switchApps(backward: true)),
        Press(name: "cmd-grave", keyCode: graveKeyCode, flags: .maskCommand, expected: .switchWindows(backward: false)),
        Press(name: "cmd-shift-grave", keyCode: graveKeyCode, flags: [.maskCommand, .maskShift], expected: .switchWindows(backward: true)),
        Press(name: "cmd-right", keyCode: rightArrowKeyCode, flags: .maskCommand, expected: .selectNext),
        Press(name: "cmd-shift-right", keyCode: rightArrowKeyCode, flags: [.maskCommand, .maskShift], expected: .selectNext),
        Press(name: "cmd-left", keyCode: leftArrowKeyCode, flags: .maskCommand, expected: .selectPrevious),
        Press(name: "cmd-up", keyCode: upArrowKeyCode, flags: .maskCommand, expected: .selectRowAbove),
        Press(name: "cmd-down", keyCode: downArrowKeyCode, flags: .maskCommand, expected: .selectRowBelow),
        Press(name: "cmd-w", keyCode: wKeyCode, flags: .maskCommand, expected: .toggleWhitelisted),
        Press(name: "cmd-f", keyCode: fKeyCode, flags: .maskCommand, expected: .toggleFilter),
        Press(name: "cmd-q", keyCode: qKeyCode, flags: .maskCommand, expected: .quit),
        Press(name: "cmd-shift-q", keyCode: qKeyCode, flags: [.maskCommand, .maskShift], expected: .batchQuit),
        Press(name: "cmd-h", keyCode: hKeyCode, flags: .maskCommand, expected: .hide),
        Press(name: "esc", keyCode: escapeKeyCode, flags: [], expected: .cancel),
        Press(name: "cmd-esc", keyCode: escapeKeyCode, flags: .maskCommand, expected: .cancel),
        Press(name: "tab", keyCode: tabKeyCode, flags: [], expected: nil),
        Press(name: "shift-q", keyCode: qKeyCode, flags: .maskShift, expected: nil),
        Press(name: "option-tab", keyCode: tabKeyCode, flags: .maskAlternate, expected: nil),
        Press(name: "cmd-a", keyCode: aKeyCode, flags: .maskCommand, expected: nil),
        Press(name: "cmd-space", keyCode: 49, flags: .maskCommand, expected: nil),
    ]

    /// The key codes are named by the US layout: AZERTY types a with its Q and z with its W, and has q and w at A and Z.
    static let azertyPresses = [
        Press(name: "cmd-q", keyCode: aKeyCode, flags: .maskCommand, expected: .quit),
        Press(name: "cmd-shift-q", keyCode: aKeyCode, flags: [.maskCommand, .maskShift], expected: .batchQuit),
        Press(name: "cmd-a", keyCode: qKeyCode, flags: .maskCommand, expected: nil),
        Press(name: "cmd-w", keyCode: 6, flags: .maskCommand, expected: .toggleWhitelisted),
        Press(name: "cmd-z", keyCode: wKeyCode, flags: .maskCommand, expected: nil),
        Press(name: "cmd-tab", keyCode: tabKeyCode, flags: .maskCommand, expected: .switchApps(backward: false)),
        Press(name: "cmd-grave", keyCode: graveKeyCode, flags: .maskCommand, expected: .switchWindows(backward: false)),
    ]

    @Test(arguments: presses)
    func decodesPress(_ press: Press) {
        #expect(getShortcut(press, layout: .us) == press.expected)
    }

    @Test(arguments: azertyPresses)
    func decodesPressOnAzerty(_ press: Press) {
        #expect(getShortcut(press, layout: .azerty) == press.expected)
    }

    private func getShortcut(_ press: Press, layout: SwitcherFakeKeyboardLayout) -> SwitcherShortcut? {
        return getSwitcherShortcut(keyCode: press.keyCode, flags: press.flags, getCommandCharacter: layout.getCommandCharacter)
    }
}
