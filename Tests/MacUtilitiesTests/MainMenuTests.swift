import AppKit
import Testing
@testable import MacUtilities

/// Which key press the main menu turns into which action, and that the action has a receiver: the field editor of a text field, or its window.
@MainActor
struct MainMenuTests {
    @Test(arguments: [("x", "cut:"), ("c", "copy:"), ("v", "paste:"), ("a", "selectAll:")])
    func editingKeyActsOnTheTextField(key: String, action: String) throws {
        let item = try #require(getItem(key: key))

        #expect(item.action == Selector(action))
        #expect(NSTextView.instancesRespond(to: Selector(action)))
    }

    @Test(arguments: [("z", "undo:"), ("Z", "redo:"), ("w", "performClose:")])
    func windowKeyActsOnTheWindow(key: String, action: String) throws {
        let item = try #require(getItem(key: key))

        #expect(item.action == Selector(action))
        #expect(NSWindow.instancesRespond(to: Selector(action)))
    }

    /// The main menu goes before the popover's own shortcuts.
    @Test(arguments: [",", "q"])
    func popoverShortcutIsLeftToThePopover(key: String) {
        #expect(getItem(key: key) == nil)
    }

    /// An upper case letter stands for the key with Shift.
    private func getItem(key: String) -> NSMenuItem? {
        let items = buildMainMenu().items.flatMap { $0.submenu!.items }

        return items.first { $0.keyEquivalent == key && $0.keyEquivalentModifierMask == .command }
    }
}
