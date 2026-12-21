import AppKit
import os

func performHotkeyAction(_ action: HotkeyAction, runCommand: (String) -> Void, toggleKeepAwake: () -> Void) {
    if action.type == .runCommand {
        Logger.hotkeys.notice("Hotkey action: runCommand \(action.target, privacy: .private)")
    } else {
        Logger.hotkeys.notice("Hotkey action: \(action.type.rawValue, privacy: .public) \(action.target, privacy: .public)")
    }

    switch action.type {
    case .activateApp: activateOrLaunchApp(bundleIdentifier: action.target)
    case .toggleApp: toggleApp(bundleIdentifier: action.target)
    case .runCommand: runCommand(action.target)
    case .toggleKeepAwake: toggleKeepAwake()
    }
}

/// Launches the app or brings it to the front; a running app with no windows gets the reopen that makes it open one.
func activateOrLaunchApp(bundleIdentifier: String) {
    guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleIdentifier) else {
        Logger.hotkeys.error("No app installed with bundle identifier \(bundleIdentifier, privacy: .public)")
        return
    }

    NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration()) { _, error in
        guard let error else { return }
        Logger.hotkeys.error("\(bundleIdentifier, privacy: .public) not opened: \(error.localizedDescription, privacy: .public)")
    }
}

/// Hides the app when it is frontmost, otherwise brings it to the front like activateOrLaunchApp.
func toggleApp(bundleIdentifier: String) {
    if let app = getRunningApp(bundleIdentifier: bundleIdentifier), app.isActive {
        app.hide()
        return
    }

    activateOrLaunchApp(bundleIdentifier: bundleIdentifier)
}

private func getRunningApp(bundleIdentifier: String) -> NSRunningApplication? {
    return NSRunningApplication.runningApplications(withBundleIdentifier: bundleIdentifier).first
}
