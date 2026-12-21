import AppKit
import ApplicationServices
import os

private typealias GetWindowID = @convention(c) (AXUIElement, UnsafeMutablePointer<CGWindowID>) -> AXError

/// The app's windows on the current Space, minimized ones included, frontmost first as the accessibility API lists them.
func getWindows(of app: RunningApp) -> [AppWindow] {
    var windows: [AppWindow] = []

    for window in getAccessibilityWindows(of: app) {
        if !isSwitchableWindow(window.serverWindow, subrole: window.subrole) { continue }
        windows.append(AppWindow(runningApp: app, element: window.element, windowID: window.windowID, title: getTitle(window.element, app: app)))
    }

    return windows
}

/// Whether the accessibility API lists a window that gets the app listed by Cmd+Tab: one on the current Space, or a minimized or hidden one on
/// any Space.
func hasAccessibilityWindow(_ app: SwitcherApp) -> Bool {
    return getAccessibilityWindows(of: app).contains { isAppWindow($0.serverWindow, subrole: $0.subrole) }
}

/// Every window the accessibility API lists for the app, palettes and invisible ones included, frontmost first. Finder's desktop, which it
/// lists as Finder's last window, is none to the window server and is left out, as is a window closed meanwhile.
private func getAccessibilityWindows(of app: SwitcherApp) -> [AccessibilityWindow] {
    let elements = getWindowElements(of: app)
    let windowIDs = elements.map { getWindowID($0) }
    let serverWindows = getWindowServerWindows(windowIDs)

    var windows: [AccessibilityWindow] = []
    for (element, windowID) in zip(elements, windowIDs) {
        guard let serverWindow = serverWindows[windowID] else { continue }
        guard let subrole = getAttribute(element, kAXSubroleAttribute) as? String else { continue }
        windows.append(AccessibilityWindow(element: element, subrole: subrole, windowID: windowID, serverWindow: serverWindow))
    }

    return windows
}

/// None, and an error in the log, when the app does not answer. A timeout only holds for the element it is set on, so the app and each window
/// get the short one: a hung app then stalls neither the listing nor the raise.
private func getWindowElements(of app: SwitcherApp) -> [AXUIElement] {
    let element = AXUIElementCreateApplication(app.processIdentifier)
    AXUIElementSetMessagingTimeout(element, 0.1)

    var value: CFTypeRef?
    let result = AXUIElementCopyAttributeValue(element, kAXWindowsAttribute as CFString, &value)
    if result != .success {
        Logger.appSwitcher.error("Windows of \(app.name, privacy: .public) (pid \(app.processIdentifier, privacy: .public)) not listed: AXError \(result.rawValue, privacy: .public)")
        return []
    }

    guard let windowElements = value as? [AXUIElement] else { return [] }
    for windowElement in windowElements {
        AXUIElementSetMessagingTimeout(windowElement, 0.1)
    }

    return windowElements
}

private func getTitle(_ window: AXUIElement, app: RunningApp) -> String {
    let title = getAttribute(window, kAXTitleAttribute) as? String ?? ""
    if title.isEmpty { return app.name }

    return title
}

/// The accessibility API has no public way from a window to its window server id, which says how the window server sees it and which the
/// thumbnail capture needs. _AXUIElementGetWindow is not in the SDK but still in the dylib; when it fails, as for Finder's desktop, the id
/// stays 0, which no window has.
private func getWindowID(_ window: AXUIElement) -> CGWindowID {
    let symbol = dlsym(dlopen(nil, RTLD_NOW), "_AXUIElementGetWindow")!
    let getWindow = unsafeBitCast(symbol, to: GetWindowID.self)

    var windowID: CGWindowID = 0
    _ = getWindow(window, &windowID)

    return windowID
}

private func getAttribute(_ element: AXUIElement, _ attribute: String) -> CFTypeRef? {
    var value: CFTypeRef?
    AXUIElementCopyAttributeValue(element, attribute as CFString, &value)

    return value
}
