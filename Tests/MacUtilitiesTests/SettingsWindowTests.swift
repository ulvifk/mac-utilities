import AppKit
import Testing
@testable import MacUtilities

/// The wiring of the real settings window, which SettingsPaneSelectionTests leaves out: a feature's pane carries the feature's name and
/// reports the window to that feature, the window's delegate is the pane selection, and General's row warns while the event tap is gone. The
/// window is never ordered front; a delegate callback is played instead.
@MainActor
struct SettingsWindowTests {
    @Test
    func featurePaneReportsTheWindowToItsFeature() throws {
        _ = NSApplication.shared.setActivationPolicy(.prohibited)
        let feature = WindowRecordingFeature()
        let loginItem = FakeLoginItem()
        let controller = AppController(
            features: [feature],
            preferences: buildPreferences(disabledFeatures: []),
            eventTap: FakeEventTap(),
            loginItem: loginItem,
            isInstalled: false,
            interface: FakeAppInterface(loginItem: loginItem)
        )
        let window = SettingsWindow(controller: controller, loginItem: loginItem)

        window.showPane(feature.identifier)
        #expect(window.title == feature.displayName, "The window's title did not follow the selected pane")
        #expect(feature.reportedWindows == [nil], "A window that was never opened was reported to the feature")

        let windowDidDeminiaturize = try #require(window.delegate?.windowDidDeminiaturize, "The window has no delegate that follows deminiaturizing")
        windowDidDeminiaturize(Notification(name: NSWindow.didDeminiaturizeNotification, object: window))
        #expect(feature.reportedWindows == [nil, window], "The window on screen was not reported to the feature of the selected pane")
        #expect(!window.isVisible)
    }

    @Test
    func generalRowWarnsWhileTheEventTapIsNotRunning() throws {
        _ = NSApplication.shared.setActivationPolicy(.prohibited)
        let eventTap = FakeEventTap()
        let controller = buildLaunchedController(features: [WindowRecordingFeature()], disabledFeatures: [], eventTap: eventTap)
        let window = SettingsWindow(controller: controller, loginItem: FakeLoginItem())
        let rows = getSubviews(of: window.contentView!).compactMap { $0 as? SettingsSidebarCellView }
        let generalBadge = try getWarningBadge(of: generalPaneIdentifier, in: rows)
        let featureBadge = try getWarningBadge(of: controller.features[0].identifier, in: rows)

        #expect(!generalBadge.isHidden, "General does not warn although the tap never started")
        #expect(generalBadge.toolTip != nil)

        eventTap.setRunning(true)
        #expect(generalBadge.isHidden, "The warning stayed once the tap ran")

        eventTap.setRunning(false)
        #expect(!generalBadge.isHidden, "General does not warn after the tap stopped")
        #expect(featureBadge.isHidden, "A feature's row carries General's warning")
    }

    private func getWarningBadge(of paneIdentifier: String, in rows: [SettingsSidebarCellView]) throws -> NSImageView {
        let row = try #require(rows.first { $0.paneIdentifier == paneIdentifier }, "The sidebar has no row for \(paneIdentifier)")
        return try #require(row.subviews.compactMap { $0 as? NSImageView }.first)
    }

    /// At every depth.
    private func getSubviews(of view: NSView) -> [NSView] {
        return view.subviews + view.subviews.flatMap { getSubviews(of: $0) }
    }
}
