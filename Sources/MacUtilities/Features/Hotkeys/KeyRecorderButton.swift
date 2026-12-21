import AppKit
import SwiftUI

private let disabledLabelAlpha: CGFloat = 0.4

/// Borderless button drawing a `KeyRecorderLabel`; a click makes it first responder and the next key press with a modifier becomes the combo.
/// Esc, a mouse press anywhere in the app or the window losing the keyboard, as it does when it closes or another app comes to the front,
/// stops recording. Disabled with the rest of a switched-off pane, it records nothing.
final class KeyRecorderButton: NSButton {
    var combo: KeyCombo? {
        didSet { showLabel() }
    }
    var onRecord: (KeyCombo) -> Void = { _ in }

    private let label = NSHostingView(rootView: KeyRecorderLabel(combo: nil, isRecording: false))
    private var eventMonitor: Any? // set while recording

    convenience init() {
        self.init(frame: .zero)

        isBordered = false
        title = ""
        label.autoresizingMask = [.width, .height]
        addSubview(label)
    }

    /// SwiftUI sets it with the pane's disabled state, but its fading stops at the label's own hosting view, so the label is faded here.
    override var isEnabled: Bool {
        didSet { label.alphaValue = isEnabled ? 1 : disabledLabelAlpha }
    }

    override var acceptsFirstResponder: Bool {
        return true
    }

    /// Keeps the label from swallowing the click.
    override func hitTest(_ point: NSPoint) -> NSView? {
        let localPoint = convert(point, from: superview)
        if !bounds.contains(localPoint) { return nil }

        return self
    }

    override func mouseDown(with event: NSEvent) {
        if !isEnabled { return }

        startRecording()
    }

    /// Every way recording ends comes through here.
    override func resignFirstResponder() -> Bool {
        if isRecording { cleanUpRecording() }

        return true
    }

    /// AppKit takes the first responder from a removed view without asking it to resign, so a row removed while recording stops here.
    override func viewWillMove(toWindow newWindow: NSWindow?) {
        super.viewWillMove(toWindow: newWindow)

        if isRecording { stopRecording() }
    }

    private func startRecording() {
        window!.makeFirstResponder(self)
        eventMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .leftMouseDown, .rightMouseDown, .otherMouseDown]) { [unowned self] event in
            self.handleEventWhileRecording(event)
        }
        NotificationCenter.default.addObserver(self, selector: #selector(stopRecording), name: NSWindow.didResignKeyNotification, object: window)

        showLabel()
    }

    /// Sees each event before the rest of the app does and returns what the app still gets of it. A key press goes no further: the main menu
    /// would take Cmd+W or Cmd+C before this button sees it. A mouse press goes on, so one on the button itself starts the recording again.
    private func handleEventWhileRecording(_ event: NSEvent) -> NSEvent? {
        if event.type == .keyDown {
            record(event)
            return nil
        }

        stopRecording()
        return event
    }

    private func record(_ event: NSEvent) {
        if Int64(event.keyCode) == escapeKeyCode {
            stopRecording()
            return
        }

        let recorded = KeyCombo(windowEvent: event)
        if recorded.modifiers.isEmpty { return }

        stopRecording()
        onRecord(recorded)
    }

    @objc private func stopRecording() {
        window!.makeFirstResponder(nil)
    }

    private func cleanUpRecording() {
        NSEvent.removeMonitor(eventMonitor!)
        eventMonitor = nil
        NotificationCenter.default.removeObserver(self, name: NSWindow.didResignKeyNotification, object: nil)

        showLabel()
    }

    private var isRecording: Bool {
        return eventMonitor != nil
    }

    /// VoiceOver reads what the label shows, the title being empty.
    private func showLabel() {
        label.rootView = KeyRecorderLabel(combo: combo, isRecording: isRecording)
        setAccessibilityLabel(label.rootView.getAccessibilityText())
    }
}
