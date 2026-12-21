import AppKit
import Testing
@testable import MacUtilities

/// When the shortcut recorder stops recording. The window is never ordered front; the tests hand its button and the application the events.
@MainActor
final class KeyRecorderButtonTests {
    private let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 200, height: 100), styleMask: [.titled, .closable], backing: .buffered, defer: true)
    private let button = KeyRecorderButton()
    private var recordedCombos: [KeyCombo] = []

    init() {
        window.isReleasedWhenClosed = false
        window.contentView!.addSubview(button)
        button.onRecord = { [unowned self] combo in self.recordedCombos.append(combo) }
    }

    @Test
    func comboPressedWhileRecordingIsRecordedOnce() {
        button.mouseDown(with: buildMousePress())

        #expect(pressCommandT(), "The main menu took a combo before the recorder")
        #expect(recordedCombos == [KeyCombo(keyCode: 17, modifiers: [.command])])

        #expect(!pressCommandT(), "The recorder went on recording after a combo")
        #expect(recordedCombos.count == 1)
    }

    @Test
    func escapeStopsRecording() {
        button.mouseDown(with: buildMousePress())

        NSApplication.shared.sendEvent(buildKeyPress(characters: "\u{1b}", keyCode: UInt16(escapeKeyCode), modifiers: []))

        expectStopped()
    }

    @Test
    func keyWithoutAModifierIsSwallowedAndRecordingGoesOn() {
        button.mouseDown(with: buildMousePress())

        NSApplication.shared.sendEvent(buildKeyPress(characters: "t", keyCode: 17, modifiers: []))

        #expect(recordedCombos.isEmpty)
        #expect(pressCommandT())
    }

    @Test
    func mousePressElsewhereStopsRecording() {
        button.mouseDown(with: buildMousePress())

        NSApplication.shared.sendEvent(buildMousePress())

        expectStopped()
    }

    @Test
    func windowLosingTheKeyboardStopsRecording() {
        button.mouseDown(with: buildMousePress())

        NotificationCenter.default.post(name: NSWindow.didResignKeyNotification, object: window)

        expectStopped()
    }

    @Test
    func anotherWindowLosingTheKeyboardKeepsRecording() {
        button.mouseDown(with: buildMousePress())

        NotificationCenter.default.post(name: NSWindow.didResignKeyNotification, object: NSWindow())

        #expect(pressCommandT())
    }

    @Test
    func removingTheButtonStopsRecording() {
        button.mouseDown(with: buildMousePress())

        button.removeFromSuperview()
        NSApplication.shared.sendEvent(buildMousePress())

        expectStopped()
    }

    @Test
    func recordingCanStartAgainAfterItStopped() {
        button.mouseDown(with: buildMousePress())
        NSApplication.shared.sendEvent(buildMousePress())

        button.mouseDown(with: buildMousePress())

        #expect(pressCommandT())
        #expect(recordedCombos.count == 1)
    }

    /// Neither records the next combo nor holds the hotkeys back, which the first responder tells the feature.
    private func expectStopped(sourceLocation: SourceLocation = #_sourceLocation) {
        #expect(!pressCommandT(), "The recorder went on recording", sourceLocation: sourceLocation)
        #expect(recordedCombos.isEmpty, sourceLocation: sourceLocation)
        #expect(window.firstResponder !== button, "The recorder kept the hotkeys from firing", sourceLocation: sourceLocation)
    }

    /// Whether the recorder took the key press, which reaches the main menu otherwise.
    private func pressCommandT() -> Bool {
        let application = NSApplication.shared
        let originalMenu = application.mainMenu
        defer { application.mainMenu = originalMenu }

        let menu = KeyPressRecordingMenu()
        application.mainMenu = menu
        application.sendEvent(buildKeyPress(characters: "t", keyCode: 17, modifiers: .command))

        return !menu.didReceiveKeyPress
    }

    private func buildKeyPress(characters: String, keyCode: UInt16, modifiers: NSEvent.ModifierFlags) -> NSEvent {
        return NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: modifiers, timestamp: 0, windowNumber: 0, context: nil,
            characters: characters, charactersIgnoringModifiers: characters, isARepeat: false, keyCode: keyCode
        )!
    }

    /// On no window, so it stands for a press anywhere in the app.
    private func buildMousePress() -> NSEvent {
        return NSEvent.mouseEvent(
            with: .leftMouseDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0, context: nil,
            eventNumber: 0, clickCount: 1, pressure: 1
        )!
    }
}
