import AppKit

/// Process identifiers of the apps by when they were last used, the most recent first: the order given at start, then each process activated
/// since moves to the front. A process leaves when it quits. Each start begins anew, since activations and quits go unheard while stopped. So
/// a process that reuses a quit one's identifier starts untracked.
final class RecentAppsTracker {
    private(set) var processIdentifiers: [pid_t] = []
    private var observers: [NSObjectProtocol] = []

    func start(from processIdentifiersByRecency: [pid_t]) {
        let notificationCenter = NSWorkspace.shared.notificationCenter

        processIdentifiers = processIdentifiersByRecency
        observers.append(notificationCenter.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { notification in
            self.moveToFront(Self.getProcessIdentifier(notification))
        })
        observers.append(notificationCenter.addObserver(forName: NSWorkspace.didTerminateApplicationNotification, object: nil, queue: .main) { notification in
            self.forget(Self.getProcessIdentifier(notification))
        })
    }

    func stop() {
        for observer in observers {
            NSWorkspace.shared.notificationCenter.removeObserver(observer)
        }
        observers = []
    }

    private func moveToFront(_ processIdentifier: pid_t) {
        forget(processIdentifier)
        processIdentifiers.insert(processIdentifier, at: 0)
    }

    private func forget(_ processIdentifier: pid_t) {
        processIdentifiers.removeAll { $0 == processIdentifier }
    }

    /// Of the app a workspace notification is about.
    private static func getProcessIdentifier(_ notification: Notification) -> pid_t {
        let app = notification.userInfo![NSWorkspace.applicationUserInfoKey] as! NSRunningApplication
        return app.processIdentifier
    }
}
