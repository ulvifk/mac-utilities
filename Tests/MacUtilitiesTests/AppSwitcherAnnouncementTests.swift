import AppKit
import Testing
@testable import MacUtilities

/// What is announced while the switcher is used, on fakes. Running are Alpha, Beta with the Dock badge 3, and Gamma; Beta is
/// selected once the panel is up.
@MainActor @Suite(.serialized)
struct AppSwitcherAnnouncementTests {
    @Test
    func openingAndEachMoveAnnounceTheSelectedApp() async throws {
        let harness = try buildHarness()

        harness.press(tabKeyCode)
        await letMainQueueRun()
        #expect(harness.announcer.announcements == ["Beta, badge 3"], "Opening did not announce the selected app")

        harness.press(tabKeyCode)
        harness.press(rightArrowKeyCode)
        #expect(harness.announcer.announcements.count == 1, "The tap callback made an announcement")
        await letMainQueueRun()
        #expect(harness.announcer.announcements == ["Beta, badge 3", "Gamma", "Alpha"], "Moves did not announce the selected app")
        await harness.finish()
    }

    @Test
    func windowsAreAnnouncedByTitle() async throws {
        let harness = try buildHarness()
        for (index, title) in ["Inbox", "Draft", "Sent"].enumerated() {
            harness.workspace.windows[index].title = title
        }

        harness.press(graveKeyCode)
        await letMainQueueRun()
        harness.press(graveKeyCode)
        await letMainQueueRun()

        #expect(harness.announcer.announcements == ["Draft", "Sent"], "Wrong windows announced")
        await harness.finish()
    }

    /// VoiceOver names the app switched to by itself.
    @Test
    func quickSwitchAnnouncesNothing() async throws {
        let harness = try buildHarness()

        await harness.pressAndHoldDelay(tabKeyCode)
        harness.press(tabKeyCode)
        harness.releaseCommand()
        await letMainQueueRun()

        #expect(harness.announcer.announcements.isEmpty, "Quick switch made an announcement")
        await harness.finish()
    }

    @Test
    func releaseDropsTheQueuedAnnouncement() async throws {
        let harness = try buildHarness()
        harness.press(tabKeyCode)
        await letMainQueueRun()

        harness.press(tabKeyCode)
        harness.releaseCommand()
        await letMainQueueRun()

        #expect(harness.announcer.announcements == ["Beta, badge 3"], "A selection was announced after switching")
        await harness.finish()
    }

    /// Closing cuts the announcement short, but not in the tap callback.
    @Test(arguments: [false, true])
    func closingStopsTheAnnouncement(cancels: Bool) async throws {
        let harness = try buildHarness()
        harness.press(tabKeyCode)
        await letMainQueueRun()

        if cancels {
            harness.press(escapeKeyCode)
        } else {
            harness.releaseCommand()
        }
        #expect(harness.announcer.isSpeaking, "The tap callback stopped the announcement")

        await letMainQueueRun()
        #expect(!harness.announcer.isSpeaking, "The announcement went on after the switcher closed")
        await harness.finish()
    }

    /// The next opening starts before the main queue gets to the stop.
    @Test
    func reopeningAtOnceStopsTheOldAnnouncement() async throws {
        let harness = try buildHarness()
        harness.press(tabKeyCode)
        await letMainQueueRun()

        harness.press(escapeKeyCode)
        await harness.pressAndHoldDelay(tabKeyCode)

        #expect(!harness.announcer.isSpeaking, "The old announcement went on into the next opening")
        await harness.finish()
    }

    /// The feature stopping, as when it is switched off or the app quits.
    @Test
    func stoppingTheFeatureStopsTheAnnouncement() async throws {
        let harness = try buildHarness()
        harness.press(tabKeyCode)
        await letMainQueueRun()

        harness.feature.stop(because: .switchedOff)
        await letMainQueueRun()

        #expect(!harness.announcer.isSpeaking, "The announcement went on after the feature stopped")
        await harness.finish()
    }

    @Test
    func shortcutsAnnounceWhatTheyDid() async throws {
        let harness = try buildHarness()
        harness.press(tabKeyCode)
        await letMainQueueRun()
        harness.announcer.announcements = []

        harness.press(wKeyCode)
        await letMainQueueRun()
        harness.press(fKeyCode)
        await letMainQueueRun()
        harness.press(qKeyCode, modifiers: [.maskCommand, .maskShift])
        await letMainQueueRun()

        #expect(harness.announcer.announcements == ["Added to Whitelist", "Showing Whitelist, Beta, badge 3", "Quitting 2 Apps"], "Wrong announcements")
        await harness.finish()
    }

    /// Alpha's quit leaves Beta selected; Beta's moves the selection to Gamma.
    @Test
    func selectedAppQuittingAnnouncesTheNext() async throws {
        let harness = try buildHarness()
        harness.press(tabKeyCode)
        await letMainQueueRun()
        harness.announcer.announcements = []

        try harness.workspace.notifyAppTerminated(0)
        await letMainQueueRun()
        #expect(harness.announcer.announcements.isEmpty, "An app quitting announced the unchanged selection")

        try harness.workspace.notifyAppTerminated(1)
        await letMainQueueRun()
        #expect(harness.announcer.announcements == ["Gamma"], "The new selection was not announced")
        await harness.finish()
    }

    @Test
    func previewAnnouncesNothing() async throws {
        let harness = try buildHarness()

        await harness.showPreview()

        #expect(harness.announcer.announcements.isEmpty, "The preview made an announcement")
        await harness.finish()
    }

    private func buildHarness() throws -> AppSwitcherTestHarness {
        let harness = AppSwitcherTestHarness()

        for (index, name) in ["Alpha", "Beta", "Gamma"].enumerated() {
            harness.workspace.runningApps[index].name = name
        }
        harness.workspace.dockBadges = [try #require(harness.workspace.runningApps[1].bundleURL): "3"]

        return harness
    }
}
