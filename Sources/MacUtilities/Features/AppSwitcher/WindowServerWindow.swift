import CoreGraphics

/// A window as the window server describes it, whichever app it belongs to and whichever Space it is on.
struct WindowServerWindow {
    let processIdentifier: pid_t
    let layer: Int
    let alpha: Double // 0 for a fully transparent window
    let isOnScreen: Bool // false while minimized, on another Space or its app hidden
}

/// [window id] -> the window, for the given ids of windows that exist. Describes only these, far cheaper than the whole session's window
/// list. CGWindowListCreateDescriptionFromArray takes the ids themselves as the array's values, not as CFNumbers; handed CFNumbers it finds
/// no window.
func getWindowServerWindows(_ windowIDs: [CGWindowID]) -> [CGWindowID: WindowServerWindow] {
    var values = windowIDs.map { UnsafeRawPointer(bitPattern: UInt($0)) }
    let array = CFArrayCreate(nil, &values, values.count, nil)!
    let descriptions = CGWindowListCreateDescriptionFromArray(array) as! [[String: Any]]

    var windows: [CGWindowID: WindowServerWindow] = [:]
    for description in descriptions {
        windows[description[kCGWindowNumber as String] as! CGWindowID] = buildWindowServerWindow(description)
    }

    return windows
}

/// The windows on the Spaces in view, of every app and on every layer, frontmost first.
func getOnScreenWindowsFrontToBack() -> [WindowServerWindow] {
    let descriptions = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as! [[String: Any]]

    return descriptions.map { buildWindowServerWindow($0) }
}

private func buildWindowServerWindow(_ description: [String: Any]) -> WindowServerWindow {
    return WindowServerWindow(
        processIdentifier: description[kCGWindowOwnerPID as String] as! pid_t,
        layer: description[kCGWindowLayer as String] as! Int,
        alpha: description[kCGWindowAlpha as String] as! Double,
        isOnScreen: description[kCGWindowIsOnscreen as String] as? Bool ?? false // the key is only there while it is
    )
}
