import AppKit
import AVFoundation

/// Speaks through a speech synthesizer while VoiceOver is on, asking for VoiceOver's own voice settings; does nothing while it is off. Not
/// through VoiceOver itself: it follows the keyboard focus, which the panel never takes, and is reported to ignore the announcement
/// notifications of an app that is not frontmost, which this one rarely is.
final class VoiceOverAnnouncer: SwitcherAnnouncer {
    private lazy var synthesizer = AVSpeechSynthesizer() // up to 35 ms on the main thread with its first use, so not before VoiceOver is on

    func announce(_ text: String) {
        if !NSWorkspace.shared.isVoiceOverEnabled { return }

        let utterance = AVSpeechUtterance(string: text)
        utterance.prefersAssistiveTechnologySettings = true

        synthesizer.stopSpeaking(at: .immediate)
        synthesizer.speak(utterance)
    }

    func stop() {
        if !NSWorkspace.shared.isVoiceOverEnabled { return }

        synthesizer.stopSpeaking(at: .immediate)
    }
}
