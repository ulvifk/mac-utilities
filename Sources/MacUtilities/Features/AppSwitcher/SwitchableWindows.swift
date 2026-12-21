import ApplicationServices

/// Where apps keep their ordinary windows, and the alerts and open panels that block the app until answered. Palettes, pinned windows and
/// menu bar strips are on layers of their own.
private let ordinaryLayers: Set<Int> = [Int(CGWindowLevelForKey(.normalWindow)), Int(CGWindowLevelForKey(.modalPanelWindow))]

/// Whether the window gets its app listed by Cmd+Tab: an ordinary one, borderless ones included, or any that Cmd+` would list. One that does
/// still does once it is minimized or its app hidden.
func isAppWindow(_ window: WindowServerWindow, subrole: String) -> Bool {
    if isOrdinaryWindow(window) { return true }

    return isSwitchableWindow(window, subrole: subrole)
}

/// The part of isAppWindow the window server can answer by itself, without asking the app for the window's subrole.
func isOrdinaryWindow(_ window: WindowServerWindow) -> Bool {
    if window.alpha == 0 { return false }

    return ordinaryLayers.contains(window.layer)
}

/// Whether Cmd+` lists the window: a standard window or a dialog, so a settings window can be switched to, but no palette, floating widget,
/// popup or other special window.
/// - a standard window pinned above the others, such as a video player's, still counts
/// - a dialog on a floating layer is a widget; but a standard window too calls itself a dialog while it is minimized or its app hidden, so there
///   the layer cannot tell a pinned one from a widget, and it counts
func isSwitchableWindow(_ window: WindowServerWindow, subrole: String) -> Bool {
    if window.alpha == 0 { return false }
    if subrole == kAXStandardWindowSubrole { return true }
    if subrole != kAXDialogSubrole { return false }
    if !window.isOnScreen { return true }

    return ordinaryLayers.contains(window.layer)
}
