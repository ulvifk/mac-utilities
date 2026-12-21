import AppKit
import Testing
@testable import MacUtilities

/// The order the tracker starts from, worked out from made-up windows, and what becomes of it as made-up apps are activated, quit and the
/// tracker restarts. The notifications go to this process's own workspace notification center, as in SwitcherSystemWorkspaceTests, whose
/// made-up apps, and the Mac's real ones, may be activated meanwhile, so the order is read for these tests' processes only.
@MainActor @Suite(.serialized)
struct RecentAppsTrackerTests {
    nonisolated static let ordinaryLayer = Int(CGWindowLevelForKey(.normalWindow))
    nonisolated static let menuBarLayer = Int(CGWindowLevelForKey(.mainMenuWindow))

    private let app = SwitcherTestRunningApplication(processIdentifier: 999_997)

    // MARK: window order

    @Test
    func frontmostAppComesFirstThenAppsByTheirFrontmostWindow() {
        let windows = [3, 7, 9, 3, 5].map { buildWindow(processIdentifier: $0) }

        #expect(getProcessIdentifiersByWindowOrder(frontmost: 7, windowsFrontToBack: windows, regularProcessIdentifiers: [3, 5, 7]) == [7, 3, 5])
    }

    /// A menu bar app in front has no place among the regular ones, but is what Cmd+Tab switches away from.
    @Test
    func frontmostAppIsKeptWhateverItsKind() {
        let windows = [buildWindow(processIdentifier: 3)]

        #expect(getProcessIdentifiersByWindowOrder(frontmost: 9, windowsFrontToBack: windows, regularProcessIdentifiers: [3]) == [9, 3])
        #expect(getProcessIdentifiersByWindowOrder(frontmost: nil, windowsFrontToBack: windows, regularProcessIdentifiers: [3]) == [3])
    }

    @Test
    func invisibleWindowsAndStripsDoNotCount() {
        let windows = [
            buildWindow(processIdentifier: 5, layer: Self.menuBarLayer),
            buildWindow(processIdentifier: 5, alpha: 0),
            buildWindow(processIdentifier: 3),
            buildWindow(processIdentifier: 5),
        ]

        #expect(getProcessIdentifiersByWindowOrder(frontmost: nil, windowsFrontToBack: windows, regularProcessIdentifiers: [3, 5]) == [3, 5])
    }

    // MARK: tracking

    @Test
    func activationsAndQuitsChangeTheStartingOrder() async {
        let tracker = RecentAppsTracker()
        let startingOrder = [999_996, app.processIdentifier, 999_995]
        tracker.start(from: startingOrder)
        #expect(tracker.processIdentifiers == startingOrder, "The starting order was not taken")

        post(NSWorkspace.didActivateApplicationNotification)
        await letMainQueueRun()
        #expect(tracker.processIdentifiers.filter { startingOrder.contains($0) } == [app.processIdentifier, 999_996, 999_995],
                "The activated app did not move to the front once")

        post(NSWorkspace.didTerminateApplicationNotification)
        await letMainQueueRun()
        #expect(tracker.processIdentifiers.filter { startingOrder.contains($0) } == [999_996, 999_995], "The quit app kept its place")
        tracker.stop()
    }

    @Test
    func restartTakesTheNewOrder() {
        let tracker = RecentAppsTracker()
        tracker.start(from: [5, 3])
        tracker.stop()

        tracker.start(from: [3, 4])

        #expect(tracker.processIdentifiers == [3, 4])
        tracker.stop()
    }

    // MARK: helpers

    private func buildWindow(processIdentifier: pid_t, layer: Int = ordinaryLayer, alpha: Double = 1) -> WindowServerWindow {
        return WindowServerWindow(processIdentifier: processIdentifier, layer: layer, alpha: alpha, isOnScreen: true)
    }

    private func post(_ name: Notification.Name) {
        NSWorkspace.shared.notificationCenter.post(name: name, object: NSWorkspace.shared, userInfo: [NSWorkspace.applicationUserInfoKey: app])
    }
}
