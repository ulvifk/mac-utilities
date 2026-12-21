@testable import MacUtilities

/// Records what the switcher has said, in order; each text is being said until the switcher stops it.
final class SwitcherFakeAnnouncer: SwitcherAnnouncer {
    var announcements: [String] = []
    private(set) var isSpeaking = false

    func announce(_ text: String) {
        announcements.append(text)
        isSpeaking = true
    }

    func stop() {
        isSpeaking = false
    }
}
