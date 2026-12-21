import AppKit
import Testing
@testable import MacUtilities

/// SystemSwitcherWorkspace hears the workspace's activate, quit, hide and unhide notifications, reading the app from the notification. They
/// are posted to this process's own workspace notification center, which reaches no other process, and name made-up apps, so the tests do
/// not depend on what Launch Services lists. What the tracker holds is read for the made-up apps only, as the real frontmost app is tracked
/// too and may change while a test runs; except in tracksTheFrontmostProcessAtStart, which reads the real frontmost app in the same main
/// queue turn as the start, so no activation can come between them.
@MainActor @Suite(.serialized)
final class SwitcherSystemWorkspaceTests {
    private let defaults = TestDefaults()
    private let workspace: SystemSwitcherWorkspace
    private let app = SwitcherTestRunningApplication(processIdentifier: 999_999)
    private let otherApp = SwitcherTestRunningApplication(processIdentifier: 999_998)

    private var terminatedProcessIdentifiers: [pid_t] = []
    private var hiddenOrShownCount = 0

    init() {
        workspace = SystemSwitcherWorkspace(batchQuitStore: BatchQuitStore(defaults: defaults.buildUserDefaults()))
    }

    deinit {
        defaults.remove()
    }

    @Test
    func reportsQuitAppByProcessIdentifier() async {
        startObserving()

        post(NSWorkspace.didTerminateApplicationNotification, about: app)
        await letMainQueueRun()

        #expect(terminatedProcessIdentifiers == [app.processIdentifier], "Quit app was not reported by its process identifier")
        #expect(hiddenOrShownCount == 0, "Quit was reported as hidden or shown")
        workspace.stopObserving()
    }

    @Test
    func tracksTheFrontmostProcessAtStart() {
        guard let frontmost = NSWorkspace.shared.frontmostApplication else { return } // none without a GUI session

        startObserving()

        #expect(workspace.getRecentlyActiveProcessIdentifiers().first == frontmost.processIdentifier, "Frontmost process at start was not tracked first")
        workspace.stopObserving()
    }

    @Test
    func tracksEachActivatedProcessOnceMostRecentFirst() async {
        startObserving()

        post(NSWorkspace.didActivateApplicationNotification, about: app)
        post(NSWorkspace.didActivateApplicationNotification, about: otherApp)
        post(NSWorkspace.didActivateApplicationNotification, about: app)
        await letMainQueueRun()

        #expect(getTrackedTestProcessIdentifiers() == [app.processIdentifier, otherApp.processIdentifier], "Activations were not tracked in order")
        workspace.stopObserving()
    }

    @Test
    func forgetsQuitProcess() async {
        startObserving()

        post(NSWorkspace.didActivateApplicationNotification, about: app)
        await letMainQueueRun()
        #expect(getTrackedTestProcessIdentifiers() == [app.processIdentifier], "Activated process was not tracked")

        post(NSWorkspace.didTerminateApplicationNotification, about: app)
        await letMainQueueRun()
        #expect(getTrackedTestProcessIdentifiers().isEmpty, "Quit process kept its place")
        workspace.stopObserving()
    }

    /// A quit while stopped goes unheard, so the process must not keep its place after the restart.
    @Test
    func forgetsProcessesTrackedBeforeARestart() async {
        startObserving()
        post(NSWorkspace.didActivateApplicationNotification, about: app)
        await letMainQueueRun()
        workspace.stopObserving()

        post(NSWorkspace.didTerminateApplicationNotification, about: app)
        startObserving()

        #expect(getTrackedTestProcessIdentifiers().isEmpty, "Process tracked before the restart kept its place")
        workspace.stopObserving()
    }

    @Test
    func reportsHiddenAndShownApps() async {
        startObserving()

        post(NSWorkspace.didHideApplicationNotification, about: app)
        await letMainQueueRun()
        #expect(hiddenOrShownCount == 1, "Hidden app was not reported")

        post(NSWorkspace.didUnhideApplicationNotification, about: app)
        await letMainQueueRun()
        #expect(hiddenOrShownCount == 2, "Shown app was not reported")
        #expect(terminatedProcessIdentifiers.isEmpty, "Hiding or showing was reported as a quit")
        workspace.stopObserving()
    }

    @Test
    func stopsReporting() async {
        startObserving()
        workspace.stopObserving()

        post(NSWorkspace.didTerminateApplicationNotification, about: app)
        post(NSWorkspace.didHideApplicationNotification, about: app)
        post(NSWorkspace.didUnhideApplicationNotification, about: app)
        await letMainQueueRun()

        #expect(terminatedProcessIdentifiers.isEmpty, "Stopped workspace reported a quit")
        #expect(hiddenOrShownCount == 0, "Stopped workspace reported hiding or showing")
    }

    /// The made-up app has no bundle identifier and answers no accessibility question, as a hung one started by swift run.
    @Test
    func unansweringAppWithoutBundleIdentifierHasNoWindows() {
        let runningApp = RunningApp(runningApplication: app)

        #expect(runningApp.bundleIdentifier == nil, "The made-up app has a bundle identifier")
        #expect(workspace.getWindows(of: runningApp).isEmpty, "Windows were listed for an app that does not answer")
        #expect(workspace.getAppsWithWindows([runningApp]).isEmpty, "An app that does not answer counted as having windows")
    }

    private func startObserving() {
        workspace.startObserving(
            onAppTerminated: { processIdentifier in self.terminatedProcessIdentifiers.append(processIdentifier) },
            onAppHiddenOrShown: { self.hiddenOrShownCount += 1 }
        )
    }

    /// Of the made-up apps, the tracked ones, most recent first.
    private func getTrackedTestProcessIdentifiers() -> [pid_t] {
        let testProcessIdentifiers = [app.processIdentifier, otherApp.processIdentifier]
        return workspace.getRecentlyActiveProcessIdentifiers().filter { testProcessIdentifiers.contains($0) }
    }

    /// As the workspace names the app in each of these notifications.
    private func post(_ name: Notification.Name, about app: NSRunningApplication) {
        NSWorkspace.shared.notificationCenter.post(name: name, object: NSWorkspace.shared, userInfo: [NSWorkspace.applicationUserInfoKey: app])
    }
}

/// An app with a process identifier of its own choosing; one beyond the ones macOS hands out is never the frontmost app the tracker starts with.
final class SwitcherTestRunningApplication: NSRunningApplication, @unchecked Sendable {
    private let chosenProcessIdentifier: pid_t

    init(processIdentifier: pid_t) {
        chosenProcessIdentifier = processIdentifier
        super.init()
    }

    override var processIdentifier: pid_t { chosenProcessIdentifier }
}
