import Foundation
import Testing
@testable import MacUtilities

/// Launching after a process of this app ended without restoring lid-closed sleep. The feature is never started, as while it is switched off.
@MainActor
struct KeepAwakeLeftDisabledTests {
    private let endedProcess: pid_t = 4242
    private let ownProcess = ProcessInfo.processInfo.processIdentifier
    private let sleepRestorationRetryInterval: TimeInterval = 5

    @Test
    func launchRestoresSleepLeftDisabled() async throws {
        let harness = KeepAwakeHarness()
        let power = harness.power
        harness.preferences.recordLidClosedSleepDisabler(endedProcess)
        let feature = harness.buildFeature()

        feature.restoreSleepLeftDisabled()
        try await waitUntil { power.pendingCommands.count == 1 }
        #expect(power.earlierProcessesWithoutWatchdog == [endedProcess], "The ended process's watchdog can still restore sleep later")
        #expect(power.watchdogLaunchCount == 1, "Nothing restores sleep if the app exits now")
        #expect(harness.preferences.lidClosedSleepDisabler == ownProcess, "A second launch would not find this one restoring sleep")

        try await harness.completeCommand(disabled: false)
        try await waitUntil { !feature.isChangingSession }
        #expect(power.commandHistory == [false], "Launch did not restore sleep once")
        #expect(feature.session == nil, "Keep Awake stayed on after restoring sleep")
        #expect(harness.menuBarSymbol == nil, "The active icon stayed after restoring sleep")
        #expect(power.watchdogTerminationCount == 1, "The watchdog outlived the restoration")
        #expect(power.heldAssertionTypes.isEmpty, "Restoring sleep held off sleep")
        #expect(harness.preferences.lidClosedSleepDisabler == nil, "The next launch would restore sleep again")
    }

    @Test
    func launchRunsNoCommandWhenSleepWasRestored() async {
        let harness = KeepAwakeHarness()
        let feature = harness.buildFeature()

        feature.restoreSleepLeftDisabled()
        await letMainQueueRun()
        #expect(harness.power.commandHistory.isEmpty)
        #expect(harness.power.watchdogLaunchCount == 0)
    }

    @Test
    func secondLaunchLeavesTheRunningInstancesSessionAlone() async {
        let harness = KeepAwakeHarness()
        let runningInstance: pid_t = 4343
        harness.power.otherInstance = runningInstance
        harness.preferences.recordLidClosedSleepDisabler(runningInstance)
        let feature = harness.buildFeature()

        feature.restoreSleepLeftDisabled()
        await letMainQueueRun()
        #expect(harness.power.commandHistory.isEmpty, "A second launch restored sleep under the running instance's session")
        #expect(harness.power.earlierProcessesWithoutWatchdog.isEmpty, "A second launch ended the running instance's watchdog")
        #expect(harness.preferences.lidClosedSleepDisabler == runningInstance, "A second launch dropped the running instance's record")
    }

    @Test
    func sessionTurnedOnMeanwhileBeginsAfterTheRestoration() async throws {
        let harness = KeepAwakeHarness()
        let power = harness.power
        power.closedLidCausesSleep = true
        harness.preferences.recordLidClosedSleepDisabler(endedProcess)
        let feature = harness.buildFeature()

        feature.restoreSleepLeftDisabled()
        feature.toggle(from: .hotkey)
        try await harness.completeCommand(disabled: false)
        try await harness.completeCommand(disabled: true)
        try await waitUntil { !feature.isChangingSession }
        #expect(power.commandHistory == [false, true], "The restoration ran under the new session")
        #expect(feature.session != nil, "The session turned on during the restoration was lost")
        #expect(harness.preferences.lidClosedSleepDisabler == ownProcess, "The new session has no record")
        #expect(power.sleepCount == 0, "The restoration slept the Mac under the new session")
    }

    @Test
    func refusedRestorationIsShownAndRetried() async throws {
        let harness = KeepAwakeHarness()
        harness.preferences.recordLidClosedSleepDisabler(endedProcess)
        let feature = harness.buildFeature()

        feature.restoreSleepLeftDisabled()
        try await harness.completeCommand(disabled: false, succeeds: false)
        try await waitUntil { !feature.isChangingSession }
        #expect(feature.isSleepRestorationRefused, "The refused restoration was hidden")
        #expect(harness.menuBarSymbol == keepAwakeSymbolName, "The icon hid that sleep is still disabled")
        #expect(harness.preferences.lidClosedSleepDisabler == ownProcess, "The next launch would not try again")

        harness.clock.advance(by: sleepRestorationRetryInterval)
        try await harness.completeCommand(disabled: false)
        try await waitUntil { !feature.isChangingSession }
        #expect(!feature.isSleepRestorationRefused)
        #expect(feature.session == nil)
        #expect(harness.preferences.lidClosedSleepDisabler == nil)
    }

    @Test
    func quitWaitsForTheRestoration() async throws {
        let harness = KeepAwakeHarness()
        harness.preferences.recordLidClosedSleepDisabler(endedProcess)
        let feature = harness.buildFeature()

        feature.restoreSleepLeftDisabled()
        let termination = Task { await feature.prepareForTermination() }
        try await harness.completeCommand(disabled: false)
        try await waitForResult(of: termination)
        #expect(harness.preferences.lidClosedSleepDisabler == nil, "Quit finished before sleep was restored")
    }
}
