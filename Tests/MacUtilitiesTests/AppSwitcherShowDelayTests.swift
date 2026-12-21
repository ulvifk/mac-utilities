import AppKit
import Testing
@testable import MacUtilities

/// The wait between the switching press and the panel, on fakes: a release in it switches without the panel, and whatever arrives in it, keys,
/// apps quitting or the feature stopping, leaves the right selection or closes the switcher for good.
@MainActor @Suite(.serialized)
struct AppSwitcherShowDelayTests {
    struct MoveScenario: CustomTestStringConvertible, Sendable {
        let name: String
        let keyCodes: [Int64]
        let expectedSelection: Int

        var testDescription: String { name }
    }

    /// From item 1 of five, three to a row, the bottom row of two centered under the top one.
    nonisolated static let moveScenarios = [
        MoveScenario(name: "tab", keyCodes: [tabKeyCode, tabKeyCode], expectedSelection: 3),
        MoveScenario(name: "right", keyCodes: [rightArrowKeyCode], expectedSelection: 2),
        MoveScenario(name: "left-wrap", keyCodes: [leftArrowKeyCode, leftArrowKeyCode], expectedSelection: 4),
        MoveScenario(name: "down", keyCodes: [downArrowKeyCode], expectedSelection: 3),
        MoveScenario(name: "up-and-tab", keyCodes: [upArrowKeyCode, tabKeyCode], expectedSelection: 4),
        MoveScenario(name: "other-list", keyCodes: [graveKeyCode], expectedSelection: 1),
    ]

    // MARK: releasing Cmd

    @Test(arguments: [false, true])
    func releaseBeforeTheDelayEndsSwitchesWithoutThePanel(listingWindows: Bool) async {
        let harness = AppSwitcherTestHarness()
        await harness.pressAndHoldDelay(AppSwitcherFeatureTests.getSwitchingKeyCode(listingWindows: listingWindows))

        harness.releaseCommand()
        harness.showDelay.end()
        await letMainQueueRun()

        #expect(harness.log.shownStates.isEmpty, "Quick switch showed the panel")
        #expect(harness.screen.thumbnailRequests.isEmpty, "Quick switch captured thumbnails")
        harness.expectActivation(listingWindows: listingWindows, selection: 1)
        await harness.finish()
    }

    @Test(arguments: [false, true])
    func panelComesOnceTheDelayEnds(listingWindows: Bool) async throws {
        let harness = AppSwitcherTestHarness()
        await harness.pressAndHoldDelay(AppSwitcherFeatureTests.getSwitchingKeyCode(listingWindows: listingWindows))
        #expect(harness.log.shownStates.isEmpty, "Panel came before the delay ended")

        harness.showDelay.end()
        #expect(harness.log.shownStates.count == 1, "Panel did not come once the delay ended")
        #expect(try #require(harness.log.shownStates.last).list.selectedIndex == 1, "Panel came with the wrong selection")

        harness.releaseCommand()
        await letMainQueueRun()
        #expect(!harness.panel.isVisible, "Release just after the panel came left it up")
        harness.expectActivation(listingWindows: listingWindows, selection: 1)
        await harness.finish()
    }

    // MARK: keys

    @Test(arguments: moveScenarios, [false, true])
    func movesDuringTheDelayCount(scenario: MoveScenario, releasesFirst: Bool) async throws {
        let harness = AppSwitcherTestHarness(itemCount: 5)
        harness.settings.panelWidthStore.setWidth(AppSwitcherOpenPanelTests.threeAppCellWidth)
        await harness.pressAndHoldDelay(tabKeyCode)

        for keyCode in scenario.keyCodes {
            harness.press(keyCode)
        }
        if !releasesFirst {
            harness.showDelay.end()
            #expect(try #require(harness.log.shownStates.last).list.selectedIndex == scenario.expectedSelection, "Panel came with the wrong selection")
        }
        harness.releaseCommand()

        #expect(harness.log.updatedStates.isEmpty, "A move before the panel was up redrew it")
        harness.expectActivation(listingWindows: false, selection: scenario.expectedSelection)
        await harness.finish()
    }

    @Test
    func cancelDuringTheDelay() async {
        let harness = AppSwitcherTestHarness()
        await harness.pressAndHoldDelay(tabKeyCode)

        harness.press(escapeKeyCode)
        harness.showDelay.end()
        harness.releaseCommand()
        await letMainQueueRun()

        #expect(harness.log.shownStates.isEmpty, "Canceled opening showed the panel")
        harness.expectNoActivation()
        await harness.finish()
    }

    /// The canceled opening's delay ends while the next one waits for its own.
    @Test
    func canceledDelayDoesNotShowTheNextOpening() async {
        let harness = AppSwitcherTestHarness()
        await harness.pressAndHoldDelay(tabKeyCode)
        harness.press(escapeKeyCode)
        await harness.pressAndHoldDelay(tabKeyCode)

        harness.showDelay.end()
        #expect(harness.log.shownStates.isEmpty, "The canceled opening's delay showed the panel")

        harness.showDelay.end()
        #expect(harness.log.shownStates.count == 1, "The next opening did not show the panel once")
        await harness.finish()
    }

    @Test
    func appShortcutsDoNothingDuringTheDelay() async throws {
        let harness = AppSwitcherTestHarness()
        await harness.pressAndHoldDelay(tabKeyCode)

        for shortcut in AppSwitcherOpenPanelTests.appShortcutKeys {
            harness.press(shortcut.keyCode, modifiers: shortcut.modifiers)
        }
        await letMainQueueRun()
        harness.showDelay.end()

        #expect(harness.settings.whitelistStore.getWhitelist().isEmpty, "Cmd+W changed the whitelist")
        #expect(!harness.settings.whitelistStore.isFilterEnabled, "Cmd+F changed the filter")
        #expect(harness.workspace.hiddenBundleIdentifiers.isEmpty, "Cmd+H hid an app")
        #expect(harness.workspace.quitBundleIdentifiers.isEmpty, "Cmd+Q quit an app")
        #expect(harness.workspace.batchQuitCount == 0, "Cmd+Shift+Q ran Batch Quit")
        #expect(harness.log.feedback.isEmpty, "An app shortcut showed feedback")
        #expect(try #require(harness.log.shownStates.last).list.selectedIndex == 1, "An app shortcut moved the selection")
        await harness.finish()
    }

    // MARK: apps quitting

    /// The app in front quits, or the selected one: the selection stays on the app used before, or moves on to the next.
    @Test(arguments: [(quitting: 0, expected: 1), (quitting: 1, expected: 2)], [false, true])
    func appQuitsDuringTheDelay(_ scenario: (quitting: Int, expected: Int), releasesFirst: Bool) async throws {
        let harness = AppSwitcherTestHarness()
        await harness.pressAndHoldDelay(tabKeyCode)

        try harness.workspace.notifyAppTerminated(pid_t(scenario.quitting))
        if !releasesFirst {
            harness.showDelay.end()
            #expect(try #require(harness.log.shownStates.last).list.count == 2, "Panel came with the quit app")
        }
        harness.releaseCommand()

        #expect(harness.log.appRemovals.isEmpty, "A quit before the panel was up removed a cell")
        harness.expectActivation(listingWindows: false, selection: scenario.expected)
        await harness.finish()
    }

    /// Of the apps the only one, or the one whose windows are listed.
    @Test(arguments: [false, true])
    func lastListedAppQuitsDuringTheDelay(listingWindows: Bool) async throws {
        let harness = AppSwitcherTestHarness(itemCount: listingWindows ? 3 : 1)
        await harness.pressAndHoldDelay(AppSwitcherFeatureTests.getSwitchingKeyCode(listingWindows: listingWindows))

        try harness.workspace.notifyAppTerminated(0)
        harness.showDelay.end()
        harness.releaseCommand()
        await letMainQueueRun()

        #expect(harness.log.shownStates.isEmpty, "Panel came with nothing left to list")
        harness.expectNoActivation()
        await harness.finish()
    }

    // MARK: stopping and the preview

    @Test
    func stopDuringTheDelay() async {
        let harness = AppSwitcherTestHarness()
        await harness.pressAndHoldDelay(tabKeyCode)

        harness.feature.stop(because: .switchedOff)
        harness.feature.start()
        harness.showDelay.end()
        harness.releaseCommand()
        await letMainQueueRun()

        #expect(harness.log.shownStates.isEmpty, "Stopped feature showed the panel")
        harness.expectNoActivation()
        await harness.finish()
    }

    @Test
    func previewStaysAsideDuringTheDelay() async {
        let harness = AppSwitcherTestHarness()
        await harness.showPreview()

        await harness.pressAndHoldDelay(tabKeyCode)
        harness.settings.appGlassStore.objectWillChange.send()
        await letMainQueueRun()
        #expect(!harness.previewPanel.isVisible, "Preview showed while the switcher was about to")

        harness.releaseCommand()
        await letMainQueueRun()
        #expect(harness.previewPanel.isVisible, "Quick switch did not restore the checked preview")
        #expect(!harness.panel.isVisible, "Quick switch showed the panel")
        await harness.finish()
    }
}
