import AppKit

/// A running app as the switcher lists it and acts on it.
protocol SwitcherApp: AnyObject {
    /// What the whitelist names the app by; nil for an app that is not a bundle, such as one started by swift run, which cannot be on it.
    var bundleIdentifier: String? { get }
    var processIdentifier: pid_t { get }
    /// Where the app's bundle is, which the Dock names its item by; nil for an app that is not a bundle.
    var bundleURL: URL? { get }
    /// The localized name, or the process identifier for an app without one.
    var name: String { get }
    var icon: NSImage? { get }
    var isHidden: Bool { get }

    /// Brings the app to the front with all its windows, unhiding it.
    func activate()
    func hide()
    /// A normal quit, so an app with unsaved changes asks first.
    func terminate()
}

extension SwitcherApp {
    /// The whitelist is a set of bundle identifiers.
    func isWhitelisted(in whitelist: Set<String>) -> Bool {
        guard let bundleIdentifier else { return false }

        return whitelist.contains(bundleIdentifier)
    }
}
