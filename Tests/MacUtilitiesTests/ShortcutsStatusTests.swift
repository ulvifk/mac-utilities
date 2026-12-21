import Testing
@testable import MacUtilities

/// What the controller says about the shortcuts as Accessibility is granted and taken away, the shortcuts are paused and an app turns Secure
/// Input on.
@MainActor
struct ShortcutsStatusTests {
    private let eventTap = FakeEventTap()

    @Test
    func followsTheEventTapWhileTheAppRuns() {
        let controller = buildLaunchedController(features: [], disabledFeatures: [], eventTap: eventTap)
        #expect(controller.shortcutsStatus == .off, "The shortcuts show as working without a tap")

        eventTap.setRunning(true)
        #expect(controller.shortcutsStatus == .active, "Accessibility granted after launch does not show")

        eventTap.setRunning(false)
        #expect(controller.shortcutsStatus == .off, "The shortcuts show as working after Accessibility was taken away")
    }

    @Test
    func tapChangesArePublished() {
        let controller = buildLaunchedController(features: [], disabledFeatures: [], eventTap: eventTap)
        var changeCount = 0
        let subscription = controller.objectWillChange.sink { changeCount += 1 }

        eventTap.setRunning(true)
        eventTap.setRunning(false)

        #expect(changeCount == 2, "The popover and General would not redraw")
        subscription.cancel()
    }

    @Test
    func secureInputBlocksRunningShortcutsOnly() {
        let controller = buildLaunchedController(features: [], disabledFeatures: [], eventTap: eventTap)
        eventTap.isSecureInputOn = true
        #expect(controller.shortcutsStatus == .off, "Secure Input hides that Accessibility is missing")

        eventTap.setRunning(true)
        #expect(controller.shortcutsStatus == .blocked, "The shortcuts show as working while macOS withholds the keys")

        controller.togglePause()
        #expect(controller.shortcutsStatus == .paused, "Secure Input hides that the shortcuts are paused")

        controller.togglePause()
        eventTap.isSecureInputOn = false
        #expect(controller.shortcutsStatus == .active)
    }

    @Test
    func onlyALostTapIsReportedAndOnlyToEnabledFeatures() {
        let enabled = CleanupRecordingFeature(identifier: "enabled", eventTap: eventTap)
        let switchedOff = CleanupRecordingFeature(identifier: "switched-off", eventTap: eventTap)
        let controller = buildLaunchedController(features: [enabled, switchedOff], disabledFeatures: [switchedOff.identifier], eventTap: eventTap)

        eventTap.setRunning(true)
        #expect(enabled.eventTapStopCount == 0, "A tap that started was reported as stopped")

        eventTap.setRunning(false)
        #expect(enabled.eventTapStopCount == 1, "The lost tap was not reported, so an open switcher would stay on screen")
        #expect(enabled.stopCount == 0, "Losing the tap stopped a feature that needs no shortcuts to go on")
        #expect(controller.enabledFeatures.map { $0.identifier } == [enabled.identifier], "Losing the tap changed which features run")
        #expect(switchedOff.eventTapStopCount == 0, "The lost tap was reported to a feature that is off")
    }
}
