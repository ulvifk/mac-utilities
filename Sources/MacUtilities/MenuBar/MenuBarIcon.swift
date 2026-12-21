import AppKit
import Combine

/// What the menu bar item's button shows: the app's glyph or a feature's symbol, either one dimmed while the shortcuts are off or paused.
final class MenuBarIcon {
    private let button: NSStatusBarButton
    private let glyph: NSImage
    private var shortcutsSubscription: AnyCancellable!

    init(button: NSStatusBarButton, glyph: NSImage) {
        self.button = button
        self.glyph = glyph
    }

    /// A feature doing something in the background shows its own symbol in the menu bar; nil shows the app's glyph.
    func setSymbol(_ symbolName: String?) {
        guard let symbolName else {
            button.image = glyph
            return
        }

        button.image = NSImage(systemSymbolName: symbolName, accessibilityDescription: "Mac Utilities")
    }

    /// Not for Secure Input: any password field turns it on for a moment, and the icon would flicker along.
    func followShortcuts(of controller: AppController) {
        shortcutsSubscription = controller.$isEventTapRunning.combineLatest(controller.$isPaused)
            .sink { [button] isEventTapRunning, isPaused in
                button.appearsDisabled = !areShortcutsLive(isEventTapRunning: isEventTapRunning, isPaused: isPaused)
            }
    }
}

/// Takes the published values, as the controller still has the old ones while it announces a change.
private func areShortcutsLive(isEventTapRunning: Bool, isPaused: Bool) -> Bool {
    if !isEventTapRunning { return false }
    if isPaused { return false }

    return true
}
