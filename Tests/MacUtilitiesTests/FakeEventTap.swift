import CoreGraphics
@testable import MacUtilities

/// Not running once started, like a tap without the Accessibility grant, until setRunning plays the grant given or taken away. sendKeyPress
/// plays the tap delivering a key press to the controller.
final class FakeEventTap: EventTap {
    var isSecureInputOn = false

    private var handle: ((CGEventType, CGEvent) -> Bool)!
    private var onRunningChanged: ((Bool) -> Void)!

    func start(handle: @escaping (CGEventType, CGEvent) -> Bool, onRunningChanged: @escaping (Bool) -> Void) {
        self.handle = handle
        self.onRunningChanged = onRunningChanged
    }

    func setRunning(_ isRunning: Bool) {
        onRunningChanged(isRunning)
    }

    func sendKeyPress() {
        _ = handle(.keyDown, CGEvent(source: nil)!)
    }
}
