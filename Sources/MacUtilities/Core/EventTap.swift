import CoreGraphics

/// Hands every key press and modifier change in the session to one handler, which returns true when the event is swallowed and must not reach
/// the focused app. The handler must never do real work, or macOS disables the tap and the keystroke falls through. Once a disabled tap is
/// back, the handler gets a modifier change with the modifiers held then, in case one was released or pressed meanwhile.
///
/// The tap runs while Accessibility is granted, which can be taken away and given back at any time.
protocol EventTap {
    /// Whether any app has Secure Input on, as a password field or a terminal's Secure Keyboard Entry does. macOS then withholds key presses
    /// from every tap, a running one included, and says nothing when it changes.
    var isSecureInputOn: Bool { get }

    /// onRunningChanged hears each time the tap starts, before this returns if it can start at once, and each time it stops.
    func start(handle: @escaping (CGEventType, CGEvent) -> Bool, onRunningChanged: @escaping (Bool) -> Void)
}
