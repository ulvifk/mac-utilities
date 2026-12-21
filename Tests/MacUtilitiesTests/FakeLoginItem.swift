import Foundation
import ServiceManagement
@testable import MacUtilities

/// Counts what is asked of the login item. Registering moves it to statusAfterRegistering and unregistering to notRegistered, as macOS would;
/// with a refusal set both throw it and leave the status alone.
final class FakeLoginItem: LoginItem {
    var status: SMAppService.Status
    private let statusAfterRegistering: SMAppService.Status
    private let refusal: Error?

    private(set) var registerCount = 0
    private(set) var unregisterCount = 0

    init(status: SMAppService.Status = .notRegistered, statusAfterRegistering: SMAppService.Status = .enabled, refusal: Error? = nil) {
        self.status = status
        self.statusAfterRegistering = statusAfterRegistering
        self.refusal = refusal
    }

    func register() throws {
        registerCount += 1
        if let refusal { throw refusal }
        status = statusAfterRegistering
    }

    func unregister() throws {
        unregisterCount += 1
        if let refusal { throw refusal }
        status = .notRegistered
    }
}
