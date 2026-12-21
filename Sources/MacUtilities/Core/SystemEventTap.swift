import Carbon
import CoreGraphics
import os

/// A tap that outlives the Accessibility grant can keep all input from reaching any app, so this is also about how long that can last.
private let permissionCheckInterval: TimeInterval = 1

/// The session-wide CoreGraphics tap. Starting it first asks for Accessibility, which the tap needs. From then on it checks the permission every
/// second, removing the tap when it is gone and creating it when it is back: macOS does not reliably say when it changes. macOS disables a
/// tap whose callback is slow; this one re-enables itself when that happens and hands on the modifiers held by then, since their changes
/// meanwhile went unheard.
final class SystemEventTap: EventTap {
    private var handle: ((CGEventType, CGEvent) -> Bool)!
    private var onRunningChanged: ((Bool) -> Void)!

    private var tap: CFMachPort?
    private var permissionTimer: DispatchSourceTimer!

    var isSecureInputOn: Bool {
        return IsSecureEventInputEnabled()
    }

    func start(handle: @escaping (CGEventType, CGEvent) -> Bool, onRunningChanged: @escaping (Bool) -> Void) {
        self.handle = handle
        self.onRunningChanged = onRunningChanged

        requestAccessibilityTrust()
        updateTap(isAllowed: isEventTapAllowed())
        checkPermissionRegularly()
    }

    /// Asks on another queue, so the main one, which every key press waits on, never waits for the answer.
    private func checkPermissionRegularly() {
        permissionTimer = DispatchSource.makeTimerSource(queue: .global(qos: .userInitiated))
        permissionTimer.schedule(deadline: .now() + permissionCheckInterval, repeating: permissionCheckInterval)
        permissionTimer.setEventHandler { [unowned self] in
            let isAllowed = isEventTapAllowed()
            DispatchQueue.main.async { self.updateTap(isAllowed: isAllowed) }
        }
        permissionTimer.resume()
    }

    private func updateTap(isAllowed: Bool) {
        let isRunning = tap != nil
        if isAllowed == isRunning { return }

        if isAllowed {
            createTap()
        } else {
            removeTap()
        }
    }

    /// macOS may still refuse the tap right after the permission came back; the next check then tries again.
    private func createTap() {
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
            Logger.core.error("Event tap refused although Accessibility permission is granted: every shortcut is off, trying again")
            return
        }

        self.tap = tap
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetCurrent(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        Logger.core.notice("Event tap created")
        onRunningChanged(true)
    }

    /// Invalidating the port takes the tap out of the event stream at once, along with its run loop source.
    private func removeTap() {
        CFMachPortInvalidate(tap!)
        tap = nil
        Logger.core.error("Accessibility permission lost: event tap removed, every shortcut is off until it is granted again")
        onRunningChanged(false)
    }

    fileprivate func handleEvent(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if isTapDisabled(type) {
            if !isEventTapAllowed() {
                DispatchQueue.main.async { self.updateTap(isAllowed: false) } // not in here, the port's own callback
                return Unmanaged.passUnretained(event)
            }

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
