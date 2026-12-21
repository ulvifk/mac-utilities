import Foundation
import IOKit.pwr_mgt

/// Owns the power assertion, the watchdog and the record of lid-closed sleep being disabled until sleep is restored successfully.
final class KeepAwakeSession {
    /// How long it was set to last when it began.
    let autoOff: KeepAwakeAutoOff
    /// nil when the session runs until turned off.
    let deactivationDate: Date?
    let keepsAwakeWithLidClosed: Bool

    private let preferences: KeepAwakePreferences
    private let powerManagement: PowerManagement

    private var assertionID: IOPMAssertionID?
    private var lidClosedSleepWatchdog: Process?

    init(autoOff: KeepAwakeAutoOff, deactivationDate: Date?, keepsAwakeWithLidClosed: Bool, preferences: KeepAwakePreferences, powerManagement: PowerManagement) {
        self.autoOff = autoOff
        self.deactivationDate = deactivationDate
        self.keepsAwakeWithLidClosed = keepsAwakeWithLidClosed
        self.preferences = preferences
        self.powerManagement = powerManagement
    }

    /// False when sudo refuses to disable lid-closed sleep; nothing is held then. The record is written before sleep is disabled and cleared
    /// only after it is restored, so sleep is never disabled without it.
    @MainActor func begin() async -> Bool {
        if !keepsAwakeWithLidClosed {
            assertionID = powerManagement.createAssertion(type: kIOPMAssertionTypePreventUserIdleSystemSleep as String)
            return true
        }

        preferences.recordLidClosedSleepDisabler(ProcessInfo.processInfo.processIdentifier)
        let watchdog = powerManagement.launchLidClosedSleepWatchdog()
        let didDisableSleep = await powerManagement.setLidClosedSleepDisabled(true)
        if !didDisableSleep {
            powerManagement.terminateLidClosedSleepWatchdog(watchdog)
            preferences.clearLidClosedSleepDisabler()
            return false
        }

        assertionID = powerManagement.createAssertion(type: kIOPMAssertionTypePreventUserIdleDisplaySleep as String)
        lidClosedSleepWatchdog = watchdog
        return true
    }

    /// Begins with the lid-closed sleep an ended process of this app left disabled, so end() restores it. That process's watchdog may still be
    /// about to restore sleep, which would hit a later session, so one watching this process replaces it. No assertion is held.
    @MainActor func takeOver(from disabler: pid_t) async {
        await powerManagement.terminateLidClosedSleepWatchdog(launchedBy: disabler)
        preferences.recordLidClosedSleepDisabler(ProcessInfo.processInfo.processIdentifier)
        lidClosedSleepWatchdog = powerManagement.launchLidClosedSleepWatchdog()
    }

    /// False when sudo refuses to restore lid-closed sleep; the assertion and watchdog are kept then, so end can be retried.
    @MainActor func end() async -> Bool {
        if let lidClosedSleepWatchdog {
            let didRestoreSleep = await powerManagement.setLidClosedSleepDisabled(false)
            if !didRestoreSleep { return false }
            powerManagement.terminateLidClosedSleepWatchdog(lidClosedSleepWatchdog)
            preferences.clearLidClosedSleepDisabler()
        }

        if let assertionID { powerManagement.releaseAssertion(assertionID) }
        return true
    }
}
