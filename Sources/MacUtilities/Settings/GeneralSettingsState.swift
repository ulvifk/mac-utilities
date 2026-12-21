import Combine
import ServiceManagement
import os

/// The login item as the General pane shows it; it can also be changed outside the app, so it is re-read on demand.
final class GeneralSettingsState: ObservableObject {
    @Published private(set) var loginItemStatus: SMAppService.Status
    @Published private(set) var loginItemError: String? // why macOS refused the last switch of the login item

    private let loginItem: LoginItem

    init(loginItem: LoginItem) {
        self.loginItem = loginItem
        loginItemStatus = loginItem.status
    }

    func refresh() {
        loginItemStatus = loginItem.status
        loginItemError = nil
    }

    /// macOS may refuse. It also reports an error when it registers the login item but holds it for the user's approval; that is what was asked
    /// for, and the status says what is missing, so it is not kept as a refusal.
    func setLaunchesAtLogin(_ enabled: Bool) {
        loginItemError = nil
        do {
            if enabled {
                try loginItem.register()
            } else {
                try loginItem.unregister()
            }
        } catch {
            Logger.core.error("Switching the login item \(enabled ? "on" : "off", privacy: .public) failed: \(error.localizedDescription, privacy: .public)")
            if loginItem.status.isRegistered != enabled { loginItemError = error.localizedDescription }
        }

        loginItemStatus = loginItem.status
    }
}
