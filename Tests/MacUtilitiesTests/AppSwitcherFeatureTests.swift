import AppKit
import Testing
@testable import MacUtilities

/// The switcher's key handling end to end, on fakes: openings and the presses queued before the panel is up, cancelling, stopping, the app
/// shortcuts and the work they queue.
@MainActor @Suite(.serialized)
struct AppSwitcherFeatureTests {
    struct OpeningScenario: CustomTestStringConvertible, Sendable {
        let name: String
        let itemCount: Int
        let backwardPresses: [Bool]
        let expectedSelection: Int?

        var testDescription: String { name }
    }

    nonisolated static let openingScenarios = [
        OpeningScenario(name: "forward", itemCount: 5, backwardPresses: [false], expectedSelection: 1),
        OpeningScenario(name: "backward", itemCount: 5, backwardPresses: [true], expectedSelection: 4),
        OpeningScenario(name: "pending-forward", itemCount: 5, backwardPresses: [false, false, false], expectedSelection: 3),
        OpeningScenario(name: "pending-backward", itemCount: 5, backwardPresses: [true, true, true], expectedSelection: 2),
        OpeningScenario(name: "mixed-forward", itemCount: 5, backwardPresses: [false, true, false], expectedSelection: 1),
        OpeningScenario(name: "mixed-backward", itemCount: 5, backwardPresses: [true, false, true], expectedSelection: 4),
        OpeningScenario(name: "opposite-cancel", itemCount: 5, backwardPresses: [true, false], expectedSelection: 0),
        OpeningScenario(name: "backward-wrap", itemCount: 3, backwardPresses: [true, true, true, true, true, true, true], expectedSelection: 2),
        OpeningScenario(name: "forward-wrap", itemCount: 3, backwardPresses: [false, false, false, false, false, false, false], expectedSelection: 1),
        OpeningScenario(name: "single-forward", itemCount: 1, backwardPresses: [false], expectedSelection: 0),
        OpeningScenario(name: "single-backward", itemCount: 1, backwardPresses: [true, true], expectedSelection: 0),
        OpeningScenario(name: "empty-forward", itemCount: 0, backwardPresses: [false], expectedSelection: nil),
        OpeningScenario(name: "empty-backward", itemCount: 0, backwardPresses: [true], expectedSelection: nil),
    ]

    /// Listed are the other three.
    nonisolated static let unlistedFrontmostScenarios = [
        OpeningScenario(name: "forward", itemCount: 3, backwardPresses: [false], expectedSelection: 0),
        OpeningScenario(name: "pending-forward", itemCount: 3, backwardPresses: [false, false], expectedSelection: 1),
        OpeningScenario(name: "forward-wrap", itemCount: 3, backwardPresses: [false, false, false, false], expectedSelection: 0),
        OpeningScenario(name: "opposite-cancel", itemCount: 3, backwardPresses: [false, true], expectedSelection: 0),
        OpeningScenario(name: "backward", itemCount: 3, backwardPresses: [true], expectedSelection: 2),
        OpeningScenario(name: "pending-backward", itemCount: 3, backwardPresses: [true, true], expectedSelection: 1),
    ]

    static func getSwitchingKeyCode(listingWindows: Bool) -> Int64 {
        return listingWindows ? graveKeyCode : tabKeyCode
    }

    // MARK: openings

    @Test(arguments: [false, true], openingScenarios)
    func opening(listingWindows: Bool, scenario: OpeningScenario) async {
        let harness = AppSwitcherTestHarness(itemCount: scenario.itemCount)

        for backward in scenario.backwardPresses {
            harness.press(Self.getSwitchingKeyCode(listingWindows: listingWindows), modifiers: backward ? [.maskCommand, .maskShift] : .maskCommand)
        }
        await letMainQueueRun()

        #expect(harness.log.shownStates.last?.list.selectedIndex == scenario.expectedSelection)
        if let state = harness.log.shownStates.last {
            #expect(state.list.isListingWindows == listingWindows, "Wrong switcher list")
            #expect(harness.log.shownStates.count == 1, "Pending presses opened multiple panels")
        }
        await harness.finish()
        harness.expectNoActivation()
    }

    @Test(arguments: [false, true])
    func cancelOpening(listingWindows: Bool) async {
        let harness = AppSwitcherTestHarness()

        harness.press(Self.getSwitchingKeyCode(listingWindows: listingWindows))
        harness.press(escapeKeyCode, modifiers: [])
        harness.releaseCommand()
        await letMainQueueRun()

        #expect(harness.log.shownStates.isEmpty, "Canceled opening showed a panel")
        harness.expectNoActivation()
        await harness.finish()
    }

    @Test(arguments: [false, true])
    func cancelAndReopen(listingWindows: Bool) async throws {
        let harness = AppSwitcherTestHarness()
        let keyCode = Self.getSwitchingKeyCode(listingWindows: listingWindows)

        harness.press(keyCode)
        harness.press(escapeKeyCode, modifiers: [])
        harness.press(keyCode, modifiers: [.maskCommand, .maskShift])
        await letMainQueueRun()

        #expect(harness.log.shownStates.count == 1, "Canceled work showed an extra panel")
        #expect(try #require(harness.log.shownStates.last).list.selectedIndex == 2, "Canceled presses changed new selection")
        harness.expectNoActivation()
        await harness.finish()
    }

    @Test(arguments: [false, true])
    func stopOpeningAndRestart(listingWindows: Bool) async throws {
        let harness = AppSwitcherTestHarness()
        let keyCode = Self.getSwitchingKeyCode(listingWindows: listingWindows)

        harness.press(keyCode)
        harness.feature.stop(because: .switchedOff)
        await letMainQueueRun()
        #expect(harness.log.shownStates.isEmpty, "Disabled feature showed a panel")

        harness.feature.start()
        harness.press(keyCode)
        await letMainQueueRun()

        #expect(harness.log.shownStates.count == 1, "Restart opened stale work")
        #expect(try #require(harness.log.shownStates.last).list.selectedIndex == 1, "Restart lost opening selection")
        harness.expectNoActivation()
        await harness.finish()
    }

    /// Accessibility taken away: neither Esc nor the release of Cmd would reach the switcher any more.
    @Test(arguments: [false, true])
    func losingTheEventTapClosesTheOpenSwitcher(listingWindows: Bool) async {
        let harness = AppSwitcherTestHarness()
        let keyCode = Self.getSwitchingKeyCode(listingWindows: listingWindows)

        harness.press(keyCode)
        await letMainQueueRun()
        #expect(harness.panel.isVisible)

        harness.feature.eventTapStopped()
        #expect(!harness.panel.isVisible, "The switcher stayed on screen with no key left to close it")

        harness.releaseCommand()
        await letMainQueueRun()
        harness.expectNoActivation()

        harness.press(keyCode)
        await letMainQueueRun()
        #expect(harness.panel.isVisible, "The switcher does not open once the tap is back")
        await harness.finish()
    }

    @Test
    func losingTheEventTapCancelsAnOpening() async {
        let harness = AppSwitcherTestHarness()

        harness.press(tabKeyCode)
        harness.feature.eventTapStopped()
        await letMainQueueRun()

        #expect(harness.log.shownStates.isEmpty, "The switcher opened with no key left to close it")
        harness.expectNoActivation()
        await harness.finish()
    }

    @Test(arguments: [false, true])
    func quickCommandRelease(listingWindows: Bool) async {
        let harness = AppSwitcherTestHarness()

        harness.press(Self.getSwitchingKeyCode(listingWindows: listingWindows), modifiers: [.maskCommand, .maskShift])
        harness.releaseCommand()
        await letMainQueueRun()

        #expect(harness.log.shownStates.isEmpty, "Quick release showed a panel")
        harness.expectActivation(listingWindows: listingWindows, selection: 2)
        await harness.finish()
    }

    @Test(arguments: [false, true])
    func releaseVisibleSelection(listingWindows: Bool) async {
        let harness = AppSwitcherTestHarness()

        harness.press(Self.getSwitchingKeyCode(listingWindows: listingWindows))
        await letMainQueueRun()
        harness.releaseCommand()
        await letMainQueueRun()

        #expect(!harness.panel.isVisible, "Released panel stayed visible")
        harness.expectActivation(listingWindows: listingWindows, selection: 1)
        await harness.finish()
    }

    @Test
    func untrackedAppsFollowTrackedOnes() async throws {
        let harness = AppSwitcherTestHarness()
        harness.workspace.recentProcessIdentifiers = [2, 0]

        harness.press(tabKeyCode)
        await letMainQueueRun()

        #expect(try #require(harness.log.shownStates.last).bundleIdentifiers == ["test.app.2", "test.app.0", "test.app.1"])
        await harness.finish()
    }

    /// Running [test.app.0 #0, test.app.0 #2, test.app.1 #1], with #0 frontmost and test.app.1 active before it.
    @Test
    func quickSwitchFromAppWithTwoInstancesGoesToThePreviousApp() async {
        let harness = AppSwitcherTestHarness(itemCount: 2)
        let secondInstance = harness.workspace.buildApp(index: 2)
        secondInstance.bundleIdentifier = "test.app.0"
        harness.workspace.runningApps.insert(secondInstance, at: 1)
        harness.workspace.recentProcessIdentifiers = [0, 1, 2]

        harness.press(tabKeyCode)
        harness.releaseCommand()
        await letMainQueueRun()

        #expect(harness.workspace.activatedBundleIdentifiers == ["test.app.1"], "Quick switch did not go to the previous app")
        await harness.finish()
    }

    // MARK: openings with the frontmost app not listed

    /// The first listed app is the one used before, so a quick Cmd+Tab goes there, whatever keeps the frontmost app #0 or #99 off the list.
    @Test(arguments: UnlistedFrontmostApp.allCases)
    func quickSwitchFromUnlistedAppGoesToThePreviousApp(_ unlistedApp: UnlistedFrontmostApp) async {
        let harness = buildHarness(frontmost: unlistedApp)

        harness.press(tabKeyCode)
        harness.releaseCommand()
        await letMainQueueRun()

        #expect(harness.workspace.activatedBundleIdentifiers == ["test.app.1"], "Quick switch skipped the previous app")
        await harness.finish()
    }

    /// Forward starts at the first app, backward at the last one as from a listed app.
    @Test(arguments: UnlistedFrontmostApp.allCases, unlistedFrontmostScenarios)
    func openingFromUnlistedApp(_ unlistedApp: UnlistedFrontmostApp, scenario: OpeningScenario) async throws {
        let harness = buildHarness(frontmost: unlistedApp)

        for backward in scenario.backwardPresses {
            harness.press(tabKeyCode, modifiers: backward ? [.maskCommand, .maskShift] : .maskCommand)
        }
        await letMainQueueRun()

        let state = try #require(harness.log.shownStates.last)
        #expect(state.bundleIdentifiers == ["test.app.1", "test.app.2", "test.app.3"], "Wrong apps listed")
        #expect(state.list.selectedIndex == scenario.expectedSelection)
        await harness.finish()
    }

    /// Its windows are listed whether or not it is itself.
    @Test(arguments: UnlistedFrontmostApp.allCases)
    func quickWindowSwitchFromUnlistedAppGoesToTheWindowBehind(_ unlistedApp: UnlistedFrontmostApp) async {
        let harness = buildHarness(frontmost: unlistedApp)

        harness.press(graveKeyCode)
        harness.releaseCommand()
        await letMainQueueRun()

        harness.expectActivation(listingWindows: true, selection: 1)
        await harness.finish()
    }

    // MARK: app shortcuts

    /// Between the switching shortcut and the panel, when no app is seen to be selected yet.
    @Test
    func appShortcutsDoNothingWhileOpening() async throws {
        let harness = AppSwitcherTestHarness()

        harness.press(tabKeyCode)
        harness.press(wKeyCode)
        harness.press(fKeyCode)
        harness.press(hKeyCode)
        harness.press(qKeyCode)
        harness.press(qKeyCode, modifiers: [.maskCommand, .maskShift])
        await letMainQueueRun()

        #expect(harness.settings.whitelistStore.getWhitelist().isEmpty, "Cmd+W changed the whitelist")
        #expect(!harness.settings.whitelistStore.isFilterEnabled, "Cmd+F changed the filter")
        #expect(harness.workspace.hiddenBundleIdentifiers.isEmpty, "Cmd+H hid an app")
        #expect(harness.workspace.quitBundleIdentifiers.isEmpty, "Cmd+Q quit an app")
        #expect(harness.workspace.batchQuitCount == 0, "Cmd+Shift+Q ran Batch Quit")
        #expect(try #require(harness.log.shownStates.last).list.selectedIndex == 1, "An app shortcut moved the selection")
        await harness.finish()
    }

    @Test
    func canceledFilter() async {
        let harness = AppSwitcherTestHarness()

        harness.press(tabKeyCode)
        await letMainQueueRun()
        harness.press(fKeyCode)
        harness.press(escapeKeyCode, modifiers: [])
        await letMainQueueRun()

        #expect(harness.log.shownStates.count == 1, "Canceled filter reopened the panel")
        #expect(!harness.settings.whitelistStore.isFilterEnabled, "Canceled filter changed the preference")
        #expect(harness.log.feedback.isEmpty, "Canceled filter showed feedback")
        await harness.finish()
    }

    @Test
    func staleFilterInNewSession() async throws {
        let harness = AppSwitcherTestHarness()

        harness.press(tabKeyCode)
        await letMainQueueRun()
        harness.press(fKeyCode)
        harness.press(escapeKeyCode, modifiers: [])
        harness.press(tabKeyCode, modifiers: [.maskCommand, .maskShift])
        await letMainQueueRun()

        #expect(harness.log.shownStates.count == 2, "Old filter rebuilt a new session")
        #expect(try #require(harness.log.shownStates.last).list.selectedIndex == 2, "Old filter changed the new selection")
        #expect(!harness.settings.whitelistStore.isFilterEnabled, "Old filter changed a new session's preference")
        await harness.finish()
    }

    @Test
    func normalFilter() async throws {
        let harness = AppSwitcherTestHarness()

        harness.press(tabKeyCode)
        await letMainQueueRun()
        harness.press(fKeyCode)
        await letMainQueueRun()

        #expect(harness.settings.whitelistStore.isFilterEnabled, "Filter was not applied")
        #expect(try #require(harness.log.shownStates.last).list.selectedIndex == 1, "Filter lost the selected app")
        #expect(harness.log.feedback.count == 1, "Filter feedback was lost")
        await harness.finish()
    }

    /// Running and tracked [test.app.0 #0, test.app.1 #1, test.app.0 #2], #2 selected.
    @Test
    func filterKeepsTheSelectedInstance() async throws {
        let harness = AppSwitcherTestHarness(itemCount: 2)
        let secondInstance = harness.workspace.buildApp(index: 2)
        secondInstance.bundleIdentifier = "test.app.0"
        harness.workspace.runningApps.append(secondInstance)
        harness.workspace.recentProcessIdentifiers = [0, 1, 2]

        harness.press(tabKeyCode)
        harness.press(tabKeyCode)
        await letMainQueueRun()
        harness.press(fKeyCode)
        await letMainQueueRun()

        #expect(try #require(harness.log.shownStates.last).list.selectedApp.processIdentifier == 2, "Filter moved the selection to another instance")
        await harness.finish()
    }

    @Test
    func stoppedFilterAndRestart() async {
        let harness = AppSwitcherTestHarness()

        harness.press(tabKeyCode)
        await letMainQueueRun()
        harness.press(fKeyCode)
        harness.feature.stop(because: .switchedOff)
        harness.feature.start()
        harness.press(tabKeyCode)
        await letMainQueueRun()

        #expect(harness.log.shownStates.count == 2, "Disabled filter reopened or rebuilt the panel")
        #expect(!harness.settings.whitelistStore.isFilterEnabled, "Disabled filter changed the preference")
        await harness.finish()
    }

    @Test
    func canceledFeedback() async {
        let harness = AppSwitcherTestHarness()

        harness.press(tabKeyCode)
        await letMainQueueRun()
        harness.press(wKeyCode)
        harness.press(escapeKeyCode, modifiers: [])
        harness.press(tabKeyCode)
        await letMainQueueRun()

        #expect(harness.log.feedback.isEmpty, "Old feedback reached the new session")
        await harness.finish()
    }

    @Test
    func acceptedQuitAfterCancel() async {
        let harness = AppSwitcherTestHarness()

        harness.press(tabKeyCode)
        await letMainQueueRun()
        harness.press(qKeyCode)
        harness.press(escapeKeyCode, modifiers: [])
        await letMainQueueRun()

        #expect(harness.workspace.quitBundleIdentifiers == ["test.app.1"], "Accepted quit was lost")
        #expect(harness.log.feedback.isEmpty, "Quit feedback outlived the switcher")
        await harness.finish()
    }

    @Test
    func acceptedBatchQuitAfterCancel() async {
        let harness = AppSwitcherTestHarness()

        harness.press(tabKeyCode)
        await letMainQueueRun()
        harness.press(qKeyCode, modifiers: [.maskCommand, .maskShift])
        harness.press(escapeKeyCode, modifiers: [])
        harness.press(tabKeyCode)
        await letMainQueueRun()

        #expect(harness.workspace.batchQuitCount == 1, "Accepted batch quit was lost")
        #expect(harness.log.feedback.isEmpty, "Batch quit feedback reached the new session")
        await harness.finish()
    }

    @Test
    func normalBatchQuit() async {
        let harness = AppSwitcherTestHarness()

        harness.press(tabKeyCode)
        await letMainQueueRun()
        harness.press(qKeyCode, modifiers: [.maskCommand, .maskShift])
        await letMainQueueRun()

        #expect(harness.workspace.batchQuitCount == 1, "Batch quit did not run")
        #expect(harness.log.feedback.count == 1, "Batch quit feedback was lost")
        await harness.finish()
    }

    @Test
    func stoppedBatchQuit() async {
        let harness = AppSwitcherTestHarness()

        harness.press(tabKeyCode)
        await letMainQueueRun()
        harness.press(qKeyCode, modifiers: [.maskCommand, .maskShift])
        harness.feature.stop(because: .switchedOff)
        await letMainQueueRun()

        #expect(harness.workspace.batchQuitCount == 0, "Disabled feature ran batch quit")
        #expect(harness.log.feedback.isEmpty, "Disabled feature showed batch quit feedback")
        await harness.finish()
    }

    // MARK: windows

    @Test
    func stoppedCommittedWindowActivation() async {
        let harness = AppSwitcherTestHarness()

        harness.press(graveKeyCode)
        await letMainQueueRun()
        harness.releaseCommand()
        harness.feature.stop(because: .switchedOff)
        harness.feature.start()
        harness.press(tabKeyCode)
        await letMainQueueRun()

        harness.expectNoActivation()
        #expect(harness.log.shownStates.count == 2, "Stopped activation reopened a panel")
        await harness.finish()
    }

    @Test
    func committedWindowActivationBeforeNextSession() async throws {
        let harness = AppSwitcherTestHarness()

        harness.press(graveKeyCode)
        await letMainQueueRun()
        harness.releaseCommand()
        harness.press(tabKeyCode)
        await letMainQueueRun()

        harness.expectActivation(listingWindows: true, selection: 1)
        #expect(try !#require(harness.log.shownStates.last).list.isListingWindows, "Committed window activation changed the new list")
        await harness.finish()
    }

    @Test
    func consecutiveCommittedWindowActivations() async {
        let harness = AppSwitcherTestHarness()

        harness.press(graveKeyCode)
        await letMainQueueRun()
        harness.releaseCommand()
        harness.press(graveKeyCode, modifiers: [.maskCommand, .maskShift])
        harness.releaseCommand()
        await letMainQueueRun()

        #expect(harness.workspace.raisedWindowIDs == [1, 2], "Consecutive gestures dropped a committed activation")
        #expect(harness.log.shownStates.count == 1, "Second quick gesture showed a panel")
        await harness.finish()
    }

    @Test
    func staleThumbnailInNewSession() async throws {
        let harness = AppSwitcherTestHarness()

        harness.press(graveKeyCode)
        await letMainQueueRun()
        let oldCapture = try harness.screen.getThumbnailRequest(at: 0)
        harness.press(escapeKeyCode, modifiers: [])
        harness.press(graveKeyCode)
        await letMainQueueRun()

        let newThumbnail = NSImage(size: NSSize(width: 2, height: 2))
        try harness.screen.getThumbnailRequest(at: 1).onCaptured(1, newThumbnail)
        oldCapture.onCaptured(1, NSImage(size: NSSize(width: 1, height: 1)))
        #expect(harness.log.updatedStates.count == 1, "Old thumbnail redrew a new session")
        #expect(try #require(harness.log.updatedStates.last).thumbnails[1] === newThumbnail, "Old thumbnail replaced the new capture")

        harness.press(escapeKeyCode, modifiers: [])
        harness.press(graveKeyCode)
        await letMainQueueRun()
        #expect(try #require(harness.log.shownStates.last).thumbnails[1] === newThumbnail, "Accepted thumbnail was not cached")
        await harness.finish()
    }

    @Test
    func stoppedThumbnailAndRestart() async throws {
        let harness = AppSwitcherTestHarness()

        harness.press(graveKeyCode)
        await letMainQueueRun()
        let oldCapture = try harness.screen.getThumbnailRequest(at: 0)
        harness.feature.stop(because: .switchedOff)
        harness.feature.start()
        harness.press(graveKeyCode)
        await letMainQueueRun()
        oldCapture.onCaptured(1, NSImage(size: NSSize(width: 1, height: 1)))

        #expect(harness.log.updatedStates.isEmpty, "Stopped capture redrew a restarted panel")
        await harness.finish()
    }

    // MARK: helpers

    /// Lists test.app.1 to test.app.3, last used in that order before the frontmost app.
    private func buildHarness(frontmost unlistedApp: UnlistedFrontmostApp) -> AppSwitcherTestHarness {
        let harness = AppSwitcherTestHarness(itemCount: 4)

        switch unlistedApp {
        case .withoutWindows:
            harness.workspace.windowlessProcessIdentifiers = [0]
        case .hiddenByTheFilter:
            for index in 1...3 {
                harness.settings.whitelistStore.setListed("test.app.\(index)", true)
            }
            harness.settings.whitelistStore.setFilterEnabled(true)
        case .accessory:
            harness.workspace.runningApps.removeFirst()
            harness.workspace.recentProcessIdentifiers = [99, 1, 2, 3]
        }

        return harness
    }
}

/// Why the app in front is not among the listed ones.
enum UnlistedFrontmostApp: CaseIterable, Sendable {
    case withoutWindows
    case hiddenByTheFilter
    /// Such as a menu bar app with a window; the workspace does not list it at all.
    case accessory
}
