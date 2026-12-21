import AppKit

private let finderBundleIdentifier = "com.apple.finder"

func getRegularRunningApps() -> [NSRunningApplication] {
    return NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular }
}

/// The running apps by when they were last used, as well as the screen tells: the frontmost one, then the regular ones with a window in view
/// by their frontmost window, since using an app brings its windows to the front. Apps without one, such as hidden ones, are left out.
func getProcessIdentifiersByWindowOrder() -> [pid_t] {
    return getProcessIdentifiersByWindowOrder(
        frontmost: NSWorkspace.shared.frontmostApplication?.processIdentifier,
        windowsFrontToBack: getOnScreenWindowsFrontToBack(),
        regularProcessIdentifiers: Set(getRegularRunningApps().map { $0.processIdentifier })
    )
}

/// The frontmost process, whatever kind of app it is, then the regular ones owning an ordinary window, each once. E.g. frontmost 7, windows of
/// [3, 7, 9, 3, 5], 9 no regular app -> [7, 3, 5]. There is no frontmost process without a GUI session.
func getProcessIdentifiersByWindowOrder(frontmost: pid_t?, windowsFrontToBack: [WindowServerWindow], regularProcessIdentifiers: Set<pid_t>) -> [pid_t] {
    var processIdentifiers: [pid_t] = []
    if let frontmost {
        processIdentifiers.append(frontmost)
    }

    for window in windowsFrontToBack {
        if !isOrdinaryWindow(window) { continue }
        if !regularProcessIdentifiers.contains(window.processIdentifier) { continue }
        if processIdentifiers.contains(window.processIdentifier) { continue }
        processIdentifiers.append(window.processIdentifier)
    }

    return processIdentifiers
}

func getAppName(_ app: NSRunningApplication) -> String {
    return app.localizedName ?? "Process \(app.processIdentifier)"
}

/// Finder is a regular app too, but quitting it closes every Finder window and the desktop icons, so neither Cmd+Q nor Batch Quit quits it.
func isQuittable(bundleIdentifier: String?) -> Bool {
    return bundleIdentifier != finderBundleIdentifier
}

/// A normal quit, so an app with unsaved changes shows its dialog and stays running. The switcher itself is an accessory app, never a regular one.
/// The quit apps' background jobs are removed once they have exited, so none stays in the Dock as running in the background.
/// Returns how many apps were asked to quit.
@discardableResult
func runBatchQuit(_ batchQuitStore: BatchQuitStore) -> Int {
    var quitApps: [NSRunningApplication] = []

    for app in getRegularRunningApps() {
        if !batchQuitStore.isBatchQuitTarget(app.bundleIdentifier) { continue }
        app.terminate()
        quitApps.append(app)
    }

    removeBackgroundJobs(of: quitApps)

    return quitApps.count
}

/// The apps with a window on any Space, so the list is the same on every Space, as with the native switcher. One AX round trip costs
/// 10-20ms, so ask every app at once. Each iteration writes its own index, so no lock is needed.
func getAppsWithWindows(_ apps: [SwitcherApp]) -> [SwitcherApp] {
    let processesWithOpenWindows = getProcessesWithOpenWindowsOnAnySpace()
    var windowed = [Bool](repeating: false, count: apps.count)

    windowed.withUnsafeMutableBufferPointer { answers in
        DispatchQueue.concurrentPerform(iterations: apps.count) { index in
            answers[index] = hasWindows(apps[index], processesWithOpenWindows: processesWithOpenWindows)
        }
    }

    return zip(apps, windowed).filter { $0.1 }.map { $0.0 }
}

/// An app without an open window may still have a minimized or hidden one, which only the accessibility API lists; that slower call is
/// skipped when the window server already found one.
private func hasWindows(_ app: SwitcherApp, processesWithOpenWindows: Set<pid_t>) -> Bool {
    if processesWithOpenWindows.contains(app.processIdentifier) { return true }

    return hasAccessibilityWindow(app)
}
