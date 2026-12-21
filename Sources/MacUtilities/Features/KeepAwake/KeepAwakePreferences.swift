import Combine
import Foundation

/// Keep Awake settings stored in UserDefaults, and the record of who disabled lid-closed sleep, which outlives a restart like the pmset setting.
final class KeepAwakePreferences: ObservableObject {
    private let autoOffKey = "keepAwakeAutoOff"
    private let lidClosedKey = "keepAwakeWithLidClosed"
    private let powerOnlyKey = "keepAwakeOnlyWhileConnectedToPower"
    private let lidClosedSleepDisablerKey = "keepAwakeLidClosedSleepDisabler"

    private let defaults: UserDefaults

    init(defaults: UserDefaults) {
        self.defaults = defaults

        defaults.register(defaults: [
            autoOffKey: KeepAwakeAutoOff.untilTurnedOff.rawValue,
            lidClosedKey: true,
            powerOnlyKey: false
        ])
    }

    var autoOff: KeepAwakeAutoOff {
        return KeepAwakeAutoOff(rawValue: defaults.string(forKey: autoOffKey)!)!
    }

    func setAutoOff(_ autoOff: KeepAwakeAutoOff) {
        objectWillChange.send()
        defaults.set(autoOff.rawValue, forKey: autoOffKey)
    }

    var keepsAwakeWithLidClosed: Bool {
        return defaults.bool(forKey: lidClosedKey)
    }

    func setKeepsAwakeWithLidClosed(_ enabled: Bool) {
        objectWillChange.send()
        defaults.set(enabled, forKey: lidClosedKey)
    }

    var onlyWhileConnectedToPower: Bool {
        return defaults.bool(forKey: powerOnlyKey)
    }

    func setOnlyWhileConnectedToPower(_ enabled: Bool) {
        objectWillChange.send()
        defaults.set(enabled, forKey: powerOnlyKey)
    }

    /// The process that disabled lid-closed sleep; nil once sleep is restored. When that process no longer runs, it left sleep disabled.
    var lidClosedSleepDisabler: pid_t? {
        return defaults.object(forKey: lidClosedSleepDisablerKey) as? pid_t
    }

    /// Written out at once, since the record is for a power loss that can come right after sleep is disabled.
    func recordLidClosedSleepDisabler(_ processIdentifier: pid_t) {
        defaults.set(processIdentifier, forKey: lidClosedSleepDisablerKey)
        defaults.synchronize()
    }

    func clearLidClosedSleepDisabler() {
        defaults.removeObject(forKey: lidClosedSleepDisablerKey)
    }
}
