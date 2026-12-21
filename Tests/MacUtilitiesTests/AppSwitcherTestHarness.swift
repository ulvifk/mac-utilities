import AppKit
import Testing
@testable import MacUtilities

/// A started App Switcher on fake apps, windows, screen and panels, its settings in a defaults domain of its own, with the key presses and
/// waits the scenarios are written in.
@MainActor
final class AppSwitcherTestHarness {
    let workspace: SwitcherFakeWorkspace
    let screen = SwitcherFakeScreen()
    let log = SwitcherPanelLog()
    let panel: SwitcherFakePanel
    let previewPanel: SwitcherFakePanel
    let settingsWindow: SwitcherTestSettingsWindow
    let settings: SwitcherSettings
    let showDelay = SwitcherFakeDelay()
    let announcer = SwitcherFakeAnnouncer()
    let feature: AppSwitcherFeature

    private let defaults = TestDefaults()

    /// That many running apps, each with a window, the first one frontmost and each one last active before the one it follows.
    init(itemCount: Int = 3, keyboardLayout: SwitcherFakeKeyboardLayout = .us) {
        _ = NSApplication.shared.setActivationPolicy(.prohibited)

        workspace = SwitcherFakeWorkspace(itemCount: itemCount)
        panel = SwitcherFakePanel(log: log)
        previewPanel = SwitcherFakePanel(log: log)
        settingsWindow = SwitcherTestSettingsWindow(contentRect: NSRect(x: 360, y: 180, width: 720, height: 540), styleMask: .titled,
                                                    backing: .buffered, defer: false)
        settings = AppSwitcherFeatureFactory.buildSettings(defaults: defaults.buildUserDefaults())
        feature = AppSwitcherFeatureFactory.buildFeature(
            settings: settings, workspace: workspace, screen: screen, panel: panel, previewPanel: previewPanel,
            getCommandCharacter: keyboardLayout.getCommandCharacter, runAfter: showDelay.run, announcer: announcer, environment: [:]
        )

        feature.start()
    }

    /// Stops the feature, lets its queued work run out and drops the defaults domain.
    func finish() async {
        feature.stop(because: .switchedOff)
        await letMainQueueRun()
        defaults.remove()
    }

    /// A press the switcher must swallow.
    func press(_ keyCode: Int64, modifiers: CGEventFlags = .maskCommand, sourceLocation: SourceLocation = #_sourceLocation) {
        #expect(sendKeyDown(keyCode, modifiers: modifiers), "Shortcut \(keyCode) was not handled", sourceLocation: sourceLocation)
    }

    /// Three presses macOS repeats while the key is held, which the switcher must swallow.
    func holdKey(_ keyCode: Int64, modifiers: CGEventFlags = .maskCommand, sourceLocation: SourceLocation = #_sourceLocation) {
        for _ in 0..<3 {
            #expect(sendKeyDown(keyCode, modifiers: modifiers, isRepeat: true), "Repeat of \(keyCode) was passed on", sourceLocation: sourceLocation)
        }
    }

    /// Whether the switcher swallowed the press; false passes it on to the focused app.
    func sendKeyDown(_ keyCode: Int64, modifiers: CGEventFlags, isRepeat: Bool = false) -> Bool {
        let event = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(keyCode), keyDown: true)!
        event.flags = modifiers
        event.setIntegerValueField(.keyboardEventAutorepeat, value: isRepeat ? 1 : 0)

        return feature.handle(type: .keyDown, event: event)
    }

    func releaseCommand(sourceLocation: SourceLocation = #_sourceLocation) {
        let event = CGEvent(keyboardEventSource: nil, virtualKey: 0, keyDown: false)!
        event.flags = []

        #expect(!feature.handle(type: .flagsChanged, event: event), "Command release must pass through", sourceLocation: sourceLocation)
    }

    /// The switching press with its list loaded and the panel still to come, until showDelay.end().
    func pressAndHoldDelay(_ keyCode: Int64, modifiers: CGEventFlags = .maskCommand) async {
        showDelay.isHeld = true
        press(keyCode, modifiers: modifiers)
        await letMainQueueRun()
    }

    /// The settings pane open and focused with Show preview checked.
    func showPreview(listingWindows: Bool = false) async {
        feature.settingsWindowChanged(settingsWindow)
        settings.previewStore.isListingWindows = listingWindows
        await letMainQueueRun()
        settings.previewStore.isShown = true
        await letMainQueueRun()
    }

    func setPreviewMode(listingWindows: Bool) async {
        settings.previewStore.isListingWindows = listingWindows
        await letMainQueueRun()
    }

    func expectNoActivation(sourceLocation: SourceLocation = #_sourceLocation) {
        #expect(workspace.activatedBundleIdentifiers.isEmpty, "Unexpected app activation", sourceLocation: sourceLocation)
        #expect(workspace.raisedWindowIDs.isEmpty, "Unexpected window activation", sourceLocation: sourceLocation)
    }

    func expectActivation(listingWindows: Bool, selection: Int, sourceLocation: SourceLocation = #_sourceLocation) {
        if listingWindows {
            #expect(workspace.raisedWindowIDs == [CGWindowID(selection)], "Wrong window activated", sourceLocation: sourceLocation)
            #expect(workspace.activatedBundleIdentifiers.isEmpty, "Window switching activated all app windows", sourceLocation: sourceLocation)
            return
        }

        #expect(workspace.activatedBundleIdentifiers == ["test.app.\(selection)"], "Wrong app activated", sourceLocation: sourceLocation)
        #expect(workspace.raisedWindowIDs.isEmpty, "App switching raised a window", sourceLocation: sourceLocation)
    }
}

extension SwitcherState {
    var bundleIdentifiers: [String?] {
        guard case .apps(let apps, _, _) = list.items else { return [] }
        return apps.map { $0.bundleIdentifier }
    }

    var windowIDs: [CGWindowID] {
        guard case .windows(let windows, _) = list.items else { return [] }
        return windows.map { $0.windowID }
    }
}

extension SwitcherList {
    /// [processIdentifier] -> Dock badge text of the listed apps; empty while windows are listed.
    var appBadges: [pid_t: String] {
        guard case .apps(_, _, let badges) = items else { return [:] }
        return badges
    }
}
