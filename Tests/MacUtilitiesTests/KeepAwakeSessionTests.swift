import Foundation
import IOKit.pwr_mgt
import Testing
@testable import MacUtilities

@MainActor
struct KeepAwakeSessionTests {
    @Test
    func failedRestorationKeepsAssertionAndWatchdogUntilRetrySucceeds() async throws {
        let harness = KeepAwakeHarness()
        let power = harness.power
        let session = harness.buildSession()
        let begin = Task { await session.begin() }
        try await harness.completeCommand(disabled: true)
        #expect(try await waitForResult(of: begin), "Session activation failed")

        let failure = Task { await session.end() }
        try await harness.completeCommand(disabled: false, succeeds: false)
        #expect(!(try await waitForResult(of: failure)), "Failed restoration must report failure")
        #expect(power.assertionReleaseCount == 0, "Failed restoration released the assertion")
        #expect(power.watchdogTerminationCount == 0, "Failed restoration stopped the watchdog")

        let retry = Task { await session.end() }
        try await harness.completeCommand(disabled: false)
        #expect(try await waitForResult(of: retry), "The next restoration should succeed")
        #expect(power.assertionReleaseCount == 1, "Successful restoration did not release the assertion once")
        #expect(power.watchdogTerminationCount == 1, "Successful restoration did not stop the watchdog once")
    }

    /// Whatever moment the power goes, disabled sleep is on record: the record spans the commands on both sides.
    @Test
    func sleepIsRecordedAsDisabledFromBeforeTheCommandUntilRestored() async throws {
        let harness = KeepAwakeHarness()
        let preferences = harness.preferences
        let ownProcess = ProcessInfo.processInfo.processIdentifier
        let session = harness.buildSession()

        let begin = Task { await session.begin() }
        try await waitUntil { harness.power.pendingCommands.count == 1 }
        #expect(preferences.lidClosedSleepDisabler == ownProcess, "Sleep was being disabled without a record")
        try await harness.completeCommand(disabled: true)
        _ = try await waitForResult(of: begin)

        let failure = Task { await session.end() }
        try await harness.completeCommand(disabled: false, succeeds: false)
        _ = try await waitForResult(of: failure)
        #expect(preferences.lidClosedSleepDisabler == ownProcess, "A failed restoration cleared the record")

        let retry = Task { await session.end() }
        try await waitUntil { harness.power.pendingCommands.count == 1 }
        #expect(preferences.lidClosedSleepDisabler == ownProcess, "The record was cleared before sleep was restored")
        try await harness.completeCommand(disabled: false)
        _ = try await waitForResult(of: retry)
        #expect(preferences.lidClosedSleepDisabler == nil, "Restored sleep stayed recorded as disabled")
    }

    @Test
    func refusedActivationLeavesNoRecord() async throws {
        let harness = KeepAwakeHarness()
        let session = harness.buildSession()

        let begin = Task { await session.begin() }
        try await harness.completeCommand(disabled: true, succeeds: false)
        #expect(!(try await waitForResult(of: begin)))
        #expect(harness.preferences.lidClosedSleepDisabler == nil, "Sleep that was never disabled stayed recorded as disabled")
    }

    @Test
    func idleSleepSessionHoldsOnlyAnAssertion() async {
        let harness = KeepAwakeHarness()
        let power = harness.power
        harness.preferences.setKeepsAwakeWithLidClosed(false)
        let session = harness.buildSession()

        #expect(await session.begin(), "An idle-sleep session should activate")
        #expect(harness.preferences.lidClosedSleepDisabler == nil, "An idle-sleep session recorded lid sleep as disabled")
        #expect(Array(power.heldAssertionTypes.values) == [kIOPMAssertionTypePreventUserIdleSystemSleep as String])
        #expect(await session.end(), "An idle-sleep session should end successfully")
        #expect(power.commandHistory.isEmpty, "An idle-sleep session changed lid sleep")
        #expect(power.watchdogLaunchCount == 0, "An idle-sleep session launched a watchdog")
        #expect(power.assertionReleaseCount == 1, "An idle-sleep session did not release its assertion")
    }
}
