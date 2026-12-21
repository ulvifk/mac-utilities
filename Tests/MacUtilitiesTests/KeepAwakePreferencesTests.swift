import Foundation
import Testing
@testable import MacUtilities

/// Each test reads back through a second KeepAwakePreferences on its own UserDefaults instance, as the next launch would, and from the plist
/// on disk under the key the app has always used.
struct KeepAwakePreferencesTests {
    private let powerOnlyKey = "keepAwakeOnlyWhileConnectedToPower"

    @Test
    func powerOptionDefaultsToOff() {
        withTestDefaults { defaults in
            #expect(!buildPreferences(defaults).onlyWhileConnectedToPower, "The power option must default to off")
        }
    }

    @Test
    func enabledPowerOptionIsLoadedByTheNextLaunch() throws {
        try withTestDefaults { defaults in
            buildPreferences(defaults).setOnlyWhileConnectedToPower(true)

            #expect(buildPreferences(defaults).onlyWhileConnectedToPower, "A new launch did not load the enabled power option")
            let storedValues = try defaults.readStoredValues()
            #expect(storedValues[powerOnlyKey] as? Bool == true, "The enabled power option did not reach the disk")
        }
    }

    @Test
    func disabledPowerOptionIsLoadedByTheNextLaunch() throws {
        try withTestDefaults { defaults in
            buildPreferences(defaults).setOnlyWhileConnectedToPower(true)
            buildPreferences(defaults).setOnlyWhileConnectedToPower(false)

            #expect(!buildPreferences(defaults).onlyWhileConnectedToPower, "A new launch did not load the disabled power option")
            let storedValues = try defaults.readStoredValues()
            #expect(storedValues[powerOnlyKey] as? Bool == false, "The disabled power option did not reach the disk")
        }
    }

    @Test
    func recordOfDisabledSleepReachesTheDiskAndTheNextLaunch() throws {
        try withTestDefaults { defaults in
            #expect(buildPreferences(defaults).lidClosedSleepDisabler == nil, "Sleep must not start out recorded as disabled")

            buildPreferences(defaults).recordLidClosedSleepDisabler(4242)
            #expect(buildPreferences(defaults).lidClosedSleepDisabler == 4242, "A new launch did not load the record")
            let storedValues = try defaults.readStoredValues()
            #expect(storedValues["keepAwakeLidClosedSleepDisabler"] as? Int == 4242, "The record did not reach the disk")

            buildPreferences(defaults).clearLidClosedSleepDisabler()
            #expect(buildPreferences(defaults).lidClosedSleepDisabler == nil, "A new launch loaded a cleared record")
        }
    }

    private func buildPreferences(_ defaults: TestDefaults) -> KeepAwakePreferences {
        return KeepAwakePreferences(defaults: defaults.buildUserDefaults())
    }

    private func withTestDefaults(_ body: (TestDefaults) throws -> Void) rethrows {
        let defaults = TestDefaults()
        defer { defaults.remove() }
        try body(defaults)
    }
}
