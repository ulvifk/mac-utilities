import SwiftUI

private let pauseTint = Color.indigo
private let activeStatusColor = Color.green
private let notWorkingStatusColor = Color.orange
private let statusDotSize: CGFloat = 8
private let statusRefreshInterval: TimeInterval = 1

/// The popover under the menu bar item: a header saying whether the shortcuts are live, the Pause tile, the enabled features' tiles, then
/// Settings and Quit.
struct MenuBarPopoverView: View {
    @ObservedObject var controller: AppController
    let openSettings: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: popoverSectionSpacing) {
            buildHeader()

            VStack(spacing: tileSpacing) {
                buildPauseTile()
                ForEach(controller.enabledFeatures, id: \.identifier) { feature in
                    feature.buildPopoverTile()
                }
            }

            buildFooter()
        }
        .padding(popoverPadding)
        .frame(width: popoverWidth)
    }

    /// The app icon's body lines up with the round buttons below it, and the title with theirs. The status is read when the popover opens and
    /// every second while it is, as Secure Input changes unannounced.
    private func buildHeader() -> some View {
        return HStack(spacing: roundButtonSpacing - popoverAppIconMargin) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: popoverAppIconSize, height: popoverAppIconSize)
            VStack(alignment: .leading, spacing: 2) {
                Text("MacUtilities")
                    .font(popoverTitleFont)
                TimelineView(.periodic(from: .now, by: statusRefreshInterval)) { _ in
                    buildStatusLine(controller.shortcutsStatus)
                }
            }
        }
        .padding(.horizontal, tilePadding - popoverAppIconMargin)
    }

    private func buildStatusLine(_ status: ShortcutsStatus) -> some View {
        return HStack(spacing: 5) {
            Circle()
                .fill(getStatusColor(status))
                .frame(width: statusDotSize, height: statusDotSize)
            Text(getStatusText(status))
                .font(secondaryLineFont)
                .foregroundStyle(.secondary)
        }
    }

    private func buildPauseTile() -> some View {
        return PopoverTile {
            PopoverRoundButtonRow(
                title: "Pause Shortcuts",
                subtitle: Text(controller.isPaused ? "On" : "Off"),
                symbolName: "pause.fill",
                tint: pauseTint,
                isFilled: controller.isPaused,
                action: controller.togglePause
            )
            .accessibilityAddTraits(.isToggle)
        }
    }

    private func buildFooter() -> some View {
        return HStack {
            Button { openSettings() } label: {
                Label("Settings…", systemImage: "gearshape")
            }
            .keyboardShortcut(",")

            Spacer()

            Button { terminateApplication() } label: {
                Label("Quit", systemImage: "power")
            }
            .keyboardShortcut("q")
        }
        .controlSize(.small)
        .buttonStyle(.glass)
        .buttonBorderShape(.capsule)
    }

    private func getStatusText(_ status: ShortcutsStatus) -> String {
        switch status {
        case .off: return "Shortcuts off — see Settings"
        case .paused: return "Paused — keys pass through untouched"
        case .blocked: return "Blocked — an app has Secure Input on"
        case .active: return "All shortcuts active"
        }
    }

    private func getStatusColor(_ status: ShortcutsStatus) -> Color {
        switch status {
        case .off, .blocked: return notWorkingStatusColor
        case .paused: return pauseTint
        case .active: return activeStatusColor
        }
    }
}
