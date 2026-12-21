import ApplicationServices
import os

/// Asks macOS to show the Accessibility prompt when the app is not trusted yet; the event tap needs the grant.
func requestAccessibilityTrust() {
    let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
    if AXIsProcessTrustedWithOptions(options) {
        Logger.core.notice("Accessibility permission granted")
        return
    }

    Logger.core.error("Accessibility permission not granted: every shortcut is off until it is, in System Settings > Privacy & Security > Accessibility")
}

/// Whether macOS allows the event tap now, which it does while Accessibility is granted. Asks macOS anew on every call, taking about 10 ms,
/// unlike AXIsProcessTrusted, whose cached answer reportedly stays true when the app is removed from the Accessibility list.
func isEventTapAllowed() -> Bool {
    return CGPreflightPostEventAccess()
}
