import ApplicationServices

/// What the accessibility API lists as one window of an app, with what the window server says of it.
struct AccessibilityWindow {
    let element: AXUIElement
    let subrole: String
    let windowID: CGWindowID
    let serverWindow: WindowServerWindow
}
