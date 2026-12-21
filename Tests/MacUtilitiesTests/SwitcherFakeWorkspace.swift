import AppKit
import Testing
@testable import MacUtilities

/// Running apps and windows held in memory; records what the switcher asks of them and what it does to them.
final class SwitcherFakeWorkspace: SwitcherWorkspace {
    var runningApps: [SwitcherFakeApp] = []
    var recentProcessIdentifiers: [pid_t] = []
    var windowlessProcessIdentifiers: Set<pid_t> = []
    /// Listed for whichever app is asked.
    var windows: [SwitcherFakeWindow] = []
    var onBringToFront: (SwitcherFakeWindow) -> Void = { _ in }
    /// [bundle URL] -> badge text, as the Dock would report it.
    var dockBadges: [URL: String] = [:]

    private(set) var runningAppQueryCount = 0
    private(set) var appsWithWindowsQueryCount = 0
    private(set) var windowQueryProcessIdentifiers: [pid_t] = [] // of the apps whose windows were asked for, in order
    private(set) var dockBadgeQueryCount = 0

    var activatedBundleIdentifiers: [String?] = []
    var quitBundleIdentifiers: [String?] = []
    var hiddenBundleIdentifiers: [String?] = []
    var raisedWindowIDs: [CGWindowID] = []
    private(set) var batchQuitCount = 0

    private var onAppTerminated: ((pid_t) -> Void)?
    private var onAppHiddenOrShown: (() -> Void)?

    /// test.app.0, test.app.1, ..., each with a window of the same number.
    init(itemCount: Int) {
        runningApps = (0..<itemCount).map { buildApp(index: $0) }
        recentProcessIdentifiers = runningApps.map { $0.processIdentifier }
        windows = (0..<itemCount).map { buildWindow(windowID: CGWindowID($0)) }
    }

    func buildApp(index: Int) -> SwitcherFakeApp {
        return SwitcherFakeApp(index: index, workspace: self)
    }

    func buildWindow(windowID: CGWindowID) -> SwitcherFakeWindow {
        return SwitcherFakeWindow(windowID: windowID, workspace: self)
    }

    func startObserving(onAppTerminated: @escaping (pid_t) -> Void, onAppHiddenOrShown: @escaping () -> Void) {
        self.onAppTerminated = onAppTerminated
        self.onAppHiddenOrShown = onAppHiddenOrShown
    }

    func stopObserving() {
        onAppTerminated = nil
        onAppHiddenOrShown = nil
    }

    /// Reports that the app quit to the observer, as NSWorkspace does.
    func notifyAppTerminated(_ processIdentifier: pid_t, sourceLocation: SourceLocation = #_sourceLocation) throws {
        let onAppTerminated = try #require(onAppTerminated, "Nothing observed app terminations", sourceLocation: sourceLocation)
        onAppTerminated(processIdentifier)
    }

    /// Reports that an app was hidden or shown to the observer, as NSWorkspace does.
    func notifyAppHiddenOrShown(sourceLocation: SourceLocation = #_sourceLocation) throws {
        let onAppHiddenOrShown = try #require(onAppHiddenOrShown, "Nothing observed apps being hidden or shown", sourceLocation: sourceLocation)
        onAppHiddenOrShown()
    }

    func getRunningApps() -> [SwitcherApp] {
        runningAppQueryCount += 1
        return runningApps
    }

    func getRecentlyActiveProcessIdentifiers() -> [pid_t] {
        return recentProcessIdentifiers
    }

    func getAppsWithWindows(_ apps: [SwitcherApp]) -> [SwitcherApp] {
        appsWithWindowsQueryCount += 1
        return apps.filter { !windowlessProcessIdentifiers.contains($0.processIdentifier) }
    }

    func getFrontmostApp() -> SwitcherApp {
        return buildApp(index: 0)
    }

    func getWindows(of app: SwitcherApp) -> [SwitcherWindow] {
        windowQueryProcessIdentifiers.append(app.processIdentifier)
        return windows
    }

    func getDockBadges() -> [URL: String] {
        dockBadgeQueryCount += 1
        return dockBadges
    }

    /// Two apps asked to quit.
    func runBatchQuit() -> Int {
        batchQuitCount += 1
        return 2
    }
}

final class SwitcherFakeApp: SwitcherApp {
    var bundleIdentifier: String?
    let processIdentifier: pid_t
    /// /Applications/Test 0.app for test.app.0; a second instance of an app shares its first's.
    var bundleURL: URL?
    let name = "Test App"
    let icon: NSImage? = NSImage(size: NSSize(width: 68, height: 68))
    var isHidden = false

    private unowned let workspace: SwitcherFakeWorkspace

    init(index: Int, workspace: SwitcherFakeWorkspace) {
        bundleIdentifier = "test.app.\(index)"
        processIdentifier = pid_t(index)
        bundleURL = URL(fileURLWithPath: "/Applications/Test \(index).app", isDirectory: true)
        self.workspace = workspace
    }

    func activate() {
        workspace.activatedBundleIdentifiers.append(bundleIdentifier)
    }

    func hide() {
        workspace.hiddenBundleIdentifiers.append(bundleIdentifier)
    }

    func terminate() {
        workspace.quitBundleIdentifiers.append(bundleIdentifier)
    }
}

struct SwitcherFakeWindow: SwitcherWindow {
    let windowID: CGWindowID
    let title = "Test Window"
    unowned let workspace: SwitcherFakeWorkspace

    func bringToFront() {
        workspace.raisedWindowIDs.append(windowID)
        workspace.onBringToFront(self)
    }
}
