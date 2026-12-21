import SwiftUI

private let accessibilityPaneURL = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
private let warningSymbolSize: CGFloat = 30

/// Shown while the event tap is not running: it needs Accessibility, so no shortcut works until the app is allowed, which starts it.
struct AccessibilityWarningCard: View {
    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: "exclamationmark.triangle.fill")
                .symbolRenderingMode(.multicolor)
                .font(.system(size: warningSymbolSize))

            VStack(alignment: .leading, spacing: 4) {
                Text("Allow Accessibility access")
                    .font(.headline)
                Text("MacUtilities sees your keyboard shortcuts through Accessibility. Until it is allowed, none of them work. Allow MacUtilities in Privacy & Security and they start working right away.")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Open Accessibility Settings") { NSWorkspace.shared.open(accessibilityPaneURL) }
                    .buttonStyle(.borderedProminent)
                    .padding(.top, 6)
            }
        }
        .padding(.vertical, 6)
    }
}
