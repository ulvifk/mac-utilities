import CoreGraphics
import os

/// The session-wide CoreGraphics tap. Starting it first asks for Accessibility, which the tap needs. macOS disables a tap whose callback is
/// slow; this one re-enables itself when that happens and hands on the modifiers held by then, since their changes meanwhile went unheard.
final class SystemEventTap: EventTap {
    private var handle: ((CGEventType, CGEvent) -> Bool)!
    private var tap: CFMachPort?

    var isRunning: Bool {
        return tap != nil
    }

    func start(handle: @escaping (CGEventType, CGEvent) -> Bool) {
        self.handle = handle
        requestAccessibilityTrust()

        let mask = (1 << CGEventType.keyDown.rawValue) | (1 << CGEventType.flagsChanged.rawValue)
        let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: CGEventMask(mask),
            callback: handleTappedEvent,
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        )

        guard let tap else {
            Logger.core.error("Event tap not created: every shortcut is off until Accessibility permission is granted and the app is relaunched")
            return
        }

        self.tap = tap
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetCurrent(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        Logger.core.notice("Event tap created")
    }

    fileprivate func handleEvent(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if isTapDisabled(type) {
            CGEvent.tapEnable(tap: tap!, enable: true)
            Logger.core.notice("Event tap disabled by the system (\(String(describing: type), privacy: .public)), re-enabled")
            _ = handle(.flagsChanged, buildCurrentModifiersEvent())
            return Unmanaged.passUnretained(event)
        }

        if handle(type, event) {
            return nil
        }

        return Unmanaged.passUnretained(event)
    }

    /// Read once the tap is back, so a change after the read reaches the tap itself.
    private func buildCurrentModifiersEvent() -> CGEvent {
        let event = CGEvent(source: nil)!

        event.type = .flagsChanged
        event.flags = CGEventSource.flagsState(.combinedSessionState)

        return event
    }

    private func isTapDisabled(_ type: CGEventType) -> Bool {
        if type == .tapDisabledByTimeout { return true }
        if type == .tapDisabledByUserInput { return true }

        return false
    }
}

private func handleTappedEvent(proxy: CGEventTapProxy, type: CGEventType, event: CGEvent, userInfo: UnsafeMutableRawPointer?) -> Unmanaged<CGEvent>? {
    let tap = Unmanaged<SystemEventTap>.fromOpaque(userInfo!).takeUnretainedValue()
    return tap.handleEvent(type: type, event: event)
}
