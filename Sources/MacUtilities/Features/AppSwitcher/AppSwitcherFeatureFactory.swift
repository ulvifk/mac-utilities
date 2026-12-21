import AppKit

/// Builds the App Switcher feature with the parts it reaches the system through.
enum AppSwitcherFeatureFactory {
    /// With APP_SWITCHER_SMOKE_TEST in the environment the feature runs the smoke test when it starts.
    static func buildFeature(settings: SwitcherSettings, workspace: SwitcherWorkspace, screen: SwitcherScreen, panel: SwitcherPanel, previewPanel: SwitcherPanel,
                      getCommandCharacter: @escaping (Int64) -> String, runAfter: @escaping (TimeInterval, @escaping () -> Void) -> Void,
                      announcer: SwitcherAnnouncer, environment: [String: String]) -> AppSwitcherFeature {
        let listLoader = SwitcherListLoader(
            workspace: workspace, screen: screen, whitelistStore: settings.whitelistStore, panelWidthStore: settings.panelWidthStore,
            dockBadgeStore: settings.dockBadgeStore
        )
        let thumbnailCache = WindowThumbnailCache(screen: screen)
        let smokeTest = environment["APP_SWITCHER_SMOKE_TEST"] == nil ? nil : AppSwitcherSmokeTest(
            panel: buildPanel(), settings: settings, listLoader: listLoader, workspace: workspace, thumbnailCache: thumbnailCache,
            environment: environment
        )

        return AppSwitcherFeature(
            workspace: workspace,
            settings: settings,
            listLoader: listLoader,
            thumbnailCache: thumbnailCache,
            panel: panel,
            preview: SwitcherPreview(panel: previewPanel, settings: settings, listLoader: listLoader, thumbnailCache: thumbnailCache),
            getCommandCharacter: getCommandCharacter,
            runAfter: runAfter,
            announcer: announcer,
            smokeTest: smokeTest
        )
    }

    /// On the system: the settings in the standard defaults, the preview's clicks passing through to the settings pane.
    static func buildFeature() -> AppSwitcherFeature {
        let settings = buildSettings(defaults: .standard)
        let previewPanel = buildPanel()
        previewPanel.ignoresMouseEvents = true

        return buildFeature(
            settings: settings,
            workspace: SystemSwitcherWorkspace(batchQuitStore: settings.batchQuitStore),
            screen: SystemSwitcherScreen(),
            panel: buildPanel(),
            previewPanel: previewPanel,
            getCommandCharacter: getCommandCharacter,
            runAfter: { delay, work in DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work) },
            announcer: VoiceOverAnnouncer(),
            environment: ProcessInfo.processInfo.environment
        )
    }

    static func buildSettings(defaults: UserDefaults) -> SwitcherSettings {
        return SwitcherSettings(
            whitelistStore: WhitelistStore(defaults: defaults),
            batchQuitStore: BatchQuitStore(defaults: defaults),
            appearanceStore: SwitcherAppearanceStore(defaults: defaults),
            dockBadgeStore: DockBadgeStore(defaults: defaults),
            appGlassStore: GlassStore(keyPrefix: "appGlass", defaultDarkness: defaultGlassDarkness, defaults: defaults),
            windowGlassStore: GlassStore(keyPrefix: "windowGlass", defaultDarkness: defaultGlassDarkness, defaults: defaults),
            appCardStore: SwitcherCardStore(key: "appCards", defaults: defaults),
            appCardGlassStore: GlassStore(keyPrefix: "appCardGlass", defaultDarkness: defaultCardDarkness, defaults: defaults),
            windowCardStore: SwitcherCardStore(key: "windowCards", defaults: defaults),
            windowCardGlassStore: GlassStore(keyPrefix: "windowCardGlass", defaultDarkness: defaultCardDarkness, defaults: defaults),
            panelWidthStore: PanelWidthStore(defaults: defaults),
            previewStore: SwitcherPreviewStore()
        )
    }

    /// Its slides follow the system's Reduce Motion setting.
    private static func buildPanel() -> GlassSwitcherPanel {
        return GlassSwitcherPanel(isMotionReduced: { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion })
    }
}
