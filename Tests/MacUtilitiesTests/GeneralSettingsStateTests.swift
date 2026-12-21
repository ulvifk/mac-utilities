import Foundation
import ServiceManagement
import Testing
@testable import MacUtilities

/// The "Launch at login" switch registers and unregisters the login item and shows the status it lands on.
struct GeneralSettingsStateTests {
    @Test
    func switchRegistersAndUnregistersTheLoginItem() {
        let loginItem = FakeLoginItem(statusAfterRegistering: .requiresApproval)
        let state = GeneralSettingsState(loginItem: loginItem)

        state.setLaunchesAtLogin(true)
        #expect(loginItem.registerCount == 1, "Switching on did not register the login item")
        #expect(state.loginItemStatus == .requiresApproval, "The switch does not show the status registering landed on")

        state.setLaunchesAtLogin(false)
        #expect(loginItem.unregisterCount == 1, "Switching off did not unregister the login item")
        #expect(state.loginItemStatus == .notRegistered)
    }

    @Test
    func refusedRegistrationKeepsTheSwitchOffAndSaysWhy() {
        let error = CocoaError(.featureUnsupported)
        let state = GeneralSettingsState(loginItem: FakeLoginItem(refusal: error))

        state.setLaunchesAtLogin(true)

        #expect(state.loginItemStatus == .notRegistered)
        #expect(state.loginItemError == error.localizedDescription, "Nothing says why the switch stayed off")

        state.refresh()
        #expect(state.loginItemError == nil, "An old refusal shows beside the status read anew")
    }

    @Test
    func refusedUnregistrationKeepsTheSwitchOnAndSaysWhy() {
        let error = CocoaError(.featureUnsupported)
        let state = GeneralSettingsState(loginItem: FakeLoginItem(status: .enabled, refusal: error))

        state.setLaunchesAtLogin(false)

        #expect(state.loginItemStatus == .enabled)
        #expect(state.loginItemError == error.localizedDescription, "Nothing says why the switch stayed on")
    }

    /// SMAppService reports launchDeniedByUser then, although the login item is registered.
    @Test
    func registrationHeldForApprovalIsNoRefusal() {
        let loginItem = FakeLoginItem(status: .requiresApproval, refusal: CocoaError(.featureUnsupported))
        let state = GeneralSettingsState(loginItem: loginItem)

        state.setLaunchesAtLogin(true)

        #expect(state.loginItemStatus == .requiresApproval)
        #expect(state.loginItemError == nil, "A login item awaiting approval shows as refused")
    }

    @Test
    func refreshRereadsTheLoginItem() {
        let loginItem = FakeLoginItem()
        let state = GeneralSettingsState(loginItem: loginItem)

        loginItem.status = .enabled
        state.refresh()

        #expect(state.loginItemStatus == .enabled, "Approving under Login Items did not show after a refresh")
    }
}
