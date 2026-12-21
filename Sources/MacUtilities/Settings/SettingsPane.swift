import AppKit
import Combine
import SwiftUI

let generalPaneIdentifier = "general"

/// One entry of the settings window: its row in the sidebar and the pane the row shows.
struct SettingsPane {
    let identifier: String
    let title: String
    let symbolName: String
    let gradient: Gradient
    /// The warning now and each time it changes, shown as a badge on the pane's row; nil for none.
    let warnings: AnyPublisher<String?, Never>
    let view: AnyView
    let onWindowChanged: (AppKit.NSWindow?) -> Void
}
