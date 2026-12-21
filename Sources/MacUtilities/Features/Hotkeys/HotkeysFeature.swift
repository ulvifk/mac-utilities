import AppKit
import SwiftUI

/// Global shortcuts that open or toggle apps, run commands and toggle keep-awake; a bound combo never reaches the focused app.
final class HotkeysFeature: Feature {
    let identifier = "hotkeys"
    let displayName = "Hotkeys"
    let summary = "Opens apps, runs commands and toggles Keep Awake with global keyboard shortcuts."
    let iconSymbolName = "command"
    let iconGradient = Gradient(colors: [.purple, .pink])

    private let store = HotkeyBindingsStore()
    private let commandRunner = CommandRunner()
    private let toggleKeepAwake: () -> Void

    init(toggleKeepAwake: @escaping () -> Void) {
        self.toggleKeepAwake = toggleKeepAwake
    }

    /// Runs the action off the tap; a held key repeats the press, and those repeats are swallowed without acting again. While the settings pane records a shortcut every combo passes, so a bound one can be recorded again.
    func handle(type: CGEventType, event: CGEvent) -> Bool {
        if type != .keyDown { return false }
        if isRecordingShortcut() { return false }

        let combo = KeyCombo(tappedEvent: event)
        guard let binding = store.bindings.first(where: { $0.key == combo }) else { return false }

        if isAutorepeat(event) { return true }

        DispatchQueue.main.async {
            performHotkeyAction(binding.action, runCommand: self.commandRunner.run, toggleKeepAwake: self.toggleKeepAwake)
        }
        return true
    }

    func buildSettingsSections() -> AnyView {
        return AnyView(HotkeysSettingsView(store: store, commandRunner: commandRunner))
    }

    private func isRecordingShortcut() -> Bool {
        return NSApp.keyWindow?.firstResponder is KeyRecorderButton
    }
}
