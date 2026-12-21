import ServiceManagement
import SwiftUI

/// Switches the app's login item on or off. When macOS refuses, the switch stays as it was and the reason shows under it; when macOS holds the
/// item under Login Items for approval, that shows with a button there.
struct LaunchAtLoginToggle: View {
    @ObservedObject var state: GeneralSettingsState

    var body: some View {
        Toggle("Launch at login", isOn: buildLaunchesAtLoginBinding())

        if let loginItemError = state.loginItemError {
            Label(loginItemError, systemImage: "exclamationmark.triangle.fill")
                .font(.callout)
                .foregroundStyle(.orange)
        }

        if state.loginItemStatus == .requiresApproval {
            LabeledContent {
                Button("Open Login Items") { SMAppService.openSystemSettingsLoginItems() }
            } label: {
                Text("Waiting for approval under Login Items")
            }
        }
    }

    private func buildLaunchesAtLoginBinding() -> Binding<Bool> {
        return Binding(
            get: { state.loginItemStatus.isRegistered },
            set: { state.setLaunchesAtLogin($0) }
        )
    }
}
