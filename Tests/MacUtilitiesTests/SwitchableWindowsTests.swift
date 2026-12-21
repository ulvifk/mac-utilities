import ApplicationServices
import Testing
@testable import MacUtilities

/// Which windows get their app listed by Cmd+Tab and which Cmd+` lists, from what the window server and the accessibility API say of them.
struct SwitchableWindowsTests {
    struct Scenario: CustomTestStringConvertible, Sendable {
        let name: String
        let subrole: String
        let level: CGWindowLevelKey
        var alpha = 1.0
        var isOnScreen = true
        let isAppWindow: Bool
        let isSwitchable: Bool

        var testDescription: String { name }
    }

    /// The subroles are the ones AppKit reports: a standard window calls itself a dialog while it is minimized or its app hidden, whereas
    /// borderless windows and palettes keep their subrole.
    static let scenarios = [
        Scenario(name: "standard", subrole: kAXStandardWindowSubrole, level: .normalWindow, isAppWindow: true, isSwitchable: true),
        Scenario(name: "dialog", subrole: kAXDialogSubrole, level: .normalWindow, isAppWindow: true, isSwitchable: true),
        Scenario(name: "modal-alert", subrole: kAXDialogSubrole, level: .modalPanelWindow, isAppWindow: true, isSwitchable: true),
        Scenario(name: "minimized", subrole: kAXDialogSubrole, level: .normalWindow, isOnScreen: false, isAppWindow: true, isSwitchable: true),
        Scenario(name: "pinned", subrole: kAXStandardWindowSubrole, level: .floatingWindow, isAppWindow: true, isSwitchable: true),
        Scenario(name: "pinned-minimized", subrole: kAXDialogSubrole, level: .floatingWindow, isOnScreen: false, isAppWindow: true, isSwitchable: true),
        Scenario(name: "borderless", subrole: kAXUnknownSubrole, level: .normalWindow, isAppWindow: true, isSwitchable: false),
        Scenario(name: "borderless-hidden", subrole: kAXUnknownSubrole, level: .normalWindow, isOnScreen: false, isAppWindow: true, isSwitchable: false),
        Scenario(name: "floating-widget", subrole: kAXDialogSubrole, level: .floatingWindow, isAppWindow: false, isSwitchable: false),
        Scenario(name: "palette", subrole: kAXFloatingWindowSubrole, level: .floatingWindow, isAppWindow: false, isSwitchable: false),
        Scenario(name: "transparent", subrole: kAXStandardWindowSubrole, level: .normalWindow, alpha: 0, isAppWindow: false, isSwitchable: false),
        Scenario(name: "transparent-minimized", subrole: kAXDialogSubrole, level: .normalWindow, alpha: 0, isOnScreen: false,
                 isAppWindow: false, isSwitchable: false),
    ]

    @Test(arguments: scenarios)
    func windowCounts(_ scenario: Scenario) {
        let window = buildWindow(level: scenario.level, alpha: scenario.alpha, isOnScreen: scenario.isOnScreen)

        #expect(MacUtilities.isAppWindow(window, subrole: scenario.subrole) == scenario.isAppWindow, "Wrong for Cmd+Tab")
        #expect(isSwitchableWindow(window, subrole: scenario.subrole) == scenario.isSwitchable, "Wrong for Cmd+`")
    }

    /// What the window server alone says of the open windows on every Space.
    @Test(arguments: [(CGWindowLevelKey.normalWindow, 1.0, true), (.normalWindow, 0.0, false), (.floatingWindow, 1.0, false), (.statusWindow, 1.0, false)])
    func openWindowCounts(level: CGWindowLevelKey, alpha: Double, expected: Bool) {
        #expect(isOrdinaryWindow(buildWindow(level: level, alpha: alpha, isOnScreen: true)) == expected)
    }

    private func buildWindow(level: CGWindowLevelKey, alpha: Double, isOnScreen: Bool) -> WindowServerWindow {
        return WindowServerWindow(processIdentifier: 1, layer: Int(CGWindowLevelForKey(level)), alpha: alpha, isOnScreen: isOnScreen)
    }
}
