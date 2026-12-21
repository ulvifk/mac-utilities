import AppKit
@testable import MacUtilities

/// A controller past its launch on the given tap and fakes for the rest, every feature enabled but the ones whose identifiers are given.
func buildLaunchedController(features: [Feature], disabledFeatures: [String], eventTap: FakeEventTap) -> AppController {
    let loginItem = FakeLoginItem()
    let controller = AppController(
        features: features,
        preferences: buildPreferences(disabledFeatures: disabledFeatures),
        eventTap: eventTap,
        loginItem: loginItem,
        isInstalled: false,
        interface: FakeAppInterface(loginItem: loginItem)
    )

    controller.applicationDidFinishLaunching(Notification(name: NSApplication.didFinishLaunchingNotification))

    return controller
}
