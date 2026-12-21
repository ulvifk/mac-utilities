import Foundation

/// The running apps and their windows as the system has them, and the changes to them the switcher follows.
protocol SwitcherWorkspace {
    /// From here on the recently activated apps are tracked, and quit apps and apps hidden or shown are reported, on the main thread.
    func startObserving(onAppTerminated: @escaping (pid_t) -> Void, onAppHiddenOrShown: @escaping () -> Void)
    func stopObserving()
    /// Regular apps, in the order the workspace lists them.
    func getRunningApps() -> [SwitcherApp]
    /// Process identifiers of the apps by when they were last used, most recent first: each one activated since observing last started, then
    /// the one frontmost at that moment and the others with a window in view then, front to back. Processes that quit are left out.
    func getRecentlyActiveProcessIdentifiers() -> [pid_t]
    /// The given apps with a window on any Space, in the given order.
    func getAppsWithWindows(_ apps: [SwitcherApp]) -> [SwitcherApp]
    func getFrontmostApp() -> SwitcherApp
    /// The app's standard windows and dialogs on the current Space, minimized ones included, frontmost first.
    func getWindows(of app: SwitcherApp) -> [SwitcherWindow]
    /// Asks the apps Batch Quit targets to quit; returns how many were asked.
    func runBatchQuit() -> Int
    /// [bundle URL] -> the badge text the Dock shows on the app's item, verbatim, e.g. "3", "12" or "•". Apps without a Dock item or a badge
    /// are left out, and every app is when the Dock cannot be read.
    func getDockBadges() -> [URL: String]
}
