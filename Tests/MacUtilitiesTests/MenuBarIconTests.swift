import AppKit
import Testing
@testable import MacUtilities

/// The menu bar icon on a button of its own, outside the menu bar.
@MainActor
struct MenuBarIconTests {
    private let button = NSStatusBarButton()
    private let glyph = buildMenuBarGlyph()
    private let icon: MenuBarIcon

    init() {
        icon = MenuBarIcon(button: button, glyph: glyph)
        icon.setSymbol(nil)
    }

    @Test
    func dimsWhileTheShortcutsAreOffOrPaused() {
        let eventTap = FakeEventTap()
        let controller = buildLaunchedController(features: [], disabledFeatures: [], eventTap: eventTap)

        icon.followShortcuts(of: controller)
        #expect(button.appearsDisabled, "The icon looks active without Accessibility")

        eventTap.setRunning(true)
        #expect(!button.appearsDisabled, "The icon stayed dimmed once the shortcuts worked")

        controller.togglePause()
        #expect(button.appearsDisabled, "The icon looks active while paused")

        controller.togglePause()
        #expect(!button.appearsDisabled, "The icon stayed dimmed after the pause")

        eventTap.setRunning(false)
        #expect(button.appearsDisabled, "The icon looks active after Accessibility was taken away")
    }

    /// Keep Awake sets its symbol while it is on, whatever the shortcuts do.
    @Test
    func keepsTheFeatureSymbolAndTheDimmingApart() {
        let eventTap = FakeEventTap()
        let controller = buildLaunchedController(features: [], disabledFeatures: [], eventTap: eventTap)
        icon.followShortcuts(of: controller)

        icon.setSymbol(keepAwakeSymbolName)
        let symbol = button.image
        #expect(symbol !== glyph, "Keep Awake's symbol does not show")
        #expect(button.appearsDisabled, "Keep Awake's symbol undid the dimming")

        eventTap.setRunning(true)
        #expect(button.image === symbol, "The shortcuts working again replaced Keep Awake's symbol")

        controller.togglePause()
        icon.setSymbol(nil)
        #expect(button.image === glyph)
        #expect(button.appearsDisabled, "Keep Awake turning off undid the dimming")
    }
}
