import AppKit

/// The app's main menu, which is never seen, the app being an accessory: AppKit looks up the editing keys of a text field and Cmd+W in it.
/// It goes before the shortcuts of the key window's views, so it leaves out the popover's Cmd+, and Cmd+Q.
///
/// - Edit: Cmd+Z, Shift+Cmd+Z, Cmd+X, Cmd+C, Cmd+V, Cmd+A
/// - Window: Cmd+W
func buildMainMenu() -> NSMenu {
    let mainMenu = NSMenu()

    mainMenu.addItem(buildSubmenu(title: "Edit", items: [
        NSMenuItem(title: "Undo", action: Selector(("undo:")), keyEquivalent: "z"),
        NSMenuItem(title: "Redo", action: Selector(("redo:")), keyEquivalent: "Z"),
        NSMenuItem(title: "Cut", action: #selector(NSText.cut), keyEquivalent: "x"),
        NSMenuItem(title: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c"),
        NSMenuItem(title: "Paste", action: #selector(NSText.paste), keyEquivalent: "v"),
        NSMenuItem(title: "Select All", action: #selector(NSText.selectAll), keyEquivalent: "a"),
    ]))
    mainMenu.addItem(buildSubmenu(title: "Window", items: [
        NSMenuItem(title: "Close", action: #selector(NSWindow.performClose), keyEquivalent: "w"),
    ]))

    return mainMenu
}

private func buildSubmenu(title: String, items: [NSMenuItem]) -> NSMenuItem {
    let submenuItem = NSMenuItem()
    let submenu = NSMenu(title: title)

    submenu.items = items
    submenuItem.submenu = submenu

    return submenuItem
}
