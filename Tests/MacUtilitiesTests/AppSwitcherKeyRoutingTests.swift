import AppKit
import Testing
@testable import MacUtilities

/// Which key presses the switcher swallows and which it passes on to the focused app, in each of its phases.
@MainActor @Suite(.serialized)
struct AppSwitcherKeyRoutingTests {
    nonisolated static let keyPresses = [
        SwitcherTestKeyPress(name: "⌘⇥", keyCode: tabKeyCode, modifiers: .maskCommand, swallowedIn: SwitcherTestPhase.allPhases),
        SwitcherTestKeyPress(name: "⇧⌘⇥", keyCode: tabKeyCode, modifiers: [.maskCommand, .maskShift], swallowedIn: SwitcherTestPhase.allPhases),
        SwitcherTestKeyPress(name: "⌘`", keyCode: graveKeyCode, modifiers: .maskCommand, swallowedIn: SwitcherTestPhase.allPhases),
        SwitcherTestKeyPress(name: "⇧⌘`", keyCode: graveKeyCode, modifiers: [.maskCommand, .maskShift], swallowedIn: SwitcherTestPhase.allPhases),
        SwitcherTestKeyPress(name: "esc", keyCode: escapeKeyCode, modifiers: [], swallowedIn: SwitcherTestPhase.activePhases),
        SwitcherTestKeyPress(name: "⌘→", keyCode: rightArrowKeyCode, modifiers: .maskCommand, swallowedIn: SwitcherTestPhase.activePhases),
        SwitcherTestKeyPress(name: "⌘←", keyCode: leftArrowKeyCode, modifiers: .maskCommand, swallowedIn: SwitcherTestPhase.activePhases),
        SwitcherTestKeyPress(name: "⌘↑", keyCode: upArrowKeyCode, modifiers: .maskCommand, swallowedIn: SwitcherTestPhase.activePhases),
        SwitcherTestKeyPress(name: "⌘↓", keyCode: downArrowKeyCode, modifiers: .maskCommand, swallowedIn: SwitcherTestPhase.activePhases),
        SwitcherTestKeyPress(name: "⌘W", keyCode: wKeyCode, modifiers: .maskCommand, swallowedIn: SwitcherTestPhase.activePhases),
        SwitcherTestKeyPress(name: "⌘F", keyCode: fKeyCode, modifiers: .maskCommand, swallowedIn: SwitcherTestPhase.activePhases),
        SwitcherTestKeyPress(name: "⌘H", keyCode: hKeyCode, modifiers: .maskCommand, swallowedIn: SwitcherTestPhase.activePhases),
        SwitcherTestKeyPress(name: "⌘Q", keyCode: qKeyCode, modifiers: .maskCommand, swallowedIn: SwitcherTestPhase.activePhases),
        SwitcherTestKeyPress(name: "⇧⌘Q", keyCode: qKeyCode, modifiers: [.maskCommand, .maskShift], swallowedIn: SwitcherTestPhase.activePhases),
        SwitcherTestKeyPress(name: "⌘A, no switcher shortcut", keyCode: aKeyCode, modifiers: .maskCommand, swallowedIn: SwitcherTestPhase.activePhases),
        SwitcherTestKeyPress(name: "⌘⌫, no switcher shortcut", keyCode: deleteKeyCode, modifiers: .maskCommand, swallowedIn: SwitcherTestPhase.activePhases),
        SwitcherTestKeyPress(name: "⇥ without ⌘", keyCode: tabKeyCode, modifiers: [], swallowedIn: SwitcherTestPhase.activePhases),
        SwitcherTestKeyPress(name: "S without ⌘", keyCode: sKeyCode, modifiers: [], swallowedIn: SwitcherTestPhase.activePhases),
    ]

    @Test(arguments: SwitcherTestPhase.allCases, keyPresses)
    func keyPress(phase: SwitcherTestPhase, keyPress: SwitcherTestKeyPress) async {
        let harness = AppSwitcherTestHarness()
        await enter(phase, harness: harness)

        let swallowed = harness.sendKeyDown(keyPress.keyCode, modifiers: keyPress.modifiers)

        #expect(swallowed == keyPress.swallowedIn.contains(phase), "\(keyPress.name) was \(swallowed ? "swallowed" : "passed on") while \(phase)")
        await harness.finish()
    }

    /// The switcher closes with its last app while Cmd+Q is still held; a new press is the app's then in front.
    @Test
    func repeatsOfAQuitThatClosedTheSwitcherAreSwallowed() async throws {
        let harness = AppSwitcherTestHarness(itemCount: 1)
        await enter(.listingApps, harness: harness)
        harness.press(qKeyCode)
        try harness.workspace.notifyAppTerminated(0)
        #expect(!harness.panel.isVisible, "Switcher stayed open without apps")

        harness.holdKey(qKeyCode)

        #expect(!harness.sendKeyDown(qKeyCode, modifiers: .maskCommand), "A new Cmd+Q was swallowed")
        #expect(!harness.sendKeyDown(qKeyCode, modifiers: .maskCommand, isRepeat: true), "The new Cmd+Q's repeat was swallowed")
        #expect(harness.workspace.quitBundleIdentifiers == ["test.app.0"], "Held Cmd+Q quit more than once")
        await harness.finish()
    }

    /// Tab let go of after Cmd types nothing into the app switched to.
    @Test
    func repeatsOfAQuickSwitchAreSwallowed() async {
        let harness = AppSwitcherTestHarness()
        harness.press(tabKeyCode)
        harness.releaseCommand()
        await letMainQueueRun()

        harness.holdKey(tabKeyCode, modifiers: [])

        await harness.finish()
    }

    @Test(arguments: SwitcherTestPhase.allCases)
    func commandReleasePassesOn(phase: SwitcherTestPhase) async {
        let harness = AppSwitcherTestHarness()
        await enter(phase, harness: harness)

        harness.releaseCommand()
        await harness.finish()
    }

    private func enter(_ phase: SwitcherTestPhase, harness: AppSwitcherTestHarness) async {
        switch phase {
        case .closed:
            return
        case .opening:
            harness.press(tabKeyCode)
        case .waitingToShow:
            await harness.pressAndHoldDelay(tabKeyCode)
        case .listingApps:
            harness.press(tabKeyCode)
            await letMainQueueRun()
        case .listingWindows:
            harness.press(graveKeyCode)
            await letMainQueueRun()
        }
    }
}

/// What the switcher is doing when a key arrives: opening is before the list has loaded on the next main-queue turn, waitingToShow
/// from then until the panel comes.
enum SwitcherTestPhase: CaseIterable, Sendable {
    case closed
    case opening
    case waitingToShow
    case listingApps
    case listingWindows

    static let allPhases = Set(allCases)
    /// From the switching shortcut until the switcher closes.
    static let activePhases: Set<SwitcherTestPhase> = [.opening, .waitingToShow, .listingApps, .listingWindows]
}

struct SwitcherTestKeyPress: CustomTestStringConvertible, Sendable {
    let name: String
    let keyCode: Int64
    let modifiers: CGEventFlags
    let swallowedIn: Set<SwitcherTestPhase>

    var testDescription: String { name }
}
