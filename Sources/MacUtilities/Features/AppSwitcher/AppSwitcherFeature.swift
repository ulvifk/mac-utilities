import AppKit
import os
import SwiftUI

/// Replaces Cmd+Tab with the switcher panel, filtered to the whitelist when the filter is on, and Cmd+` with the same panel listing the
/// frontmost app's windows.
final class AppSwitcherFeature: Feature {
    let identifier = "app-switcher"
    let displayName = "App Switcher"
    let summary = "Replaces ⌘Tab and ⌘` with a glass switcher for apps and their windows."
    let iconSymbolName = "rectangle.stack.fill"
    let iconGradient = Gradient(colors: [.blue, .indigo])

    private let workspace: SwitcherWorkspace
    private let settings: SwitcherSettings
    private let listLoader: SwitcherListLoader
    private let thumbnailCache: WindowThumbnailCache
    private let panel: SwitcherPanel
    private let preview: SwitcherPreview
    /// [key code] -> the character the key types with Cmd held on the current keyboard layout
    private let getCommandCharacter: (Int64) -> String
    private let smokeTest: AppSwitcherSmokeTest?

    private var phase = SwitcherPhase.closed
    /// Of the last key press, when it was swallowed; nil once another press was passed on.
    private var swallowedKeyCode: Int64?
    /// Renewed when the feature stops.
    private let featureSession = SwitcherSession()
    /// Renewed when an opening starts and when the switcher closes.
    private let switcherSession = SwitcherSession()

    init(workspace: SwitcherWorkspace, settings: SwitcherSettings, listLoader: SwitcherListLoader, thumbnailCache: WindowThumbnailCache, panel: SwitcherPanel,
         preview: SwitcherPreview, getCommandCharacter: @escaping (Int64) -> String, smokeTest: AppSwitcherSmokeTest?) {
        self.workspace = workspace
        self.settings = settings
        self.listLoader = listLoader
        self.thumbnailCache = thumbnailCache
        self.panel = panel
        self.preview = preview
        self.getCommandCharacter = getCommandCharacter
        self.smokeTest = smokeTest

        panel.onCellClicked = { [unowned self] index in self.activateClickedCell(index) }
        panel.onWidthDragged = { [unowned self] width in self.resizePanel(toWidth: width) }
    }

    func start() {
        workspace.startObserving(
            onAppTerminated: { [unowned self] processIdentifier in self.handleAppTermination(processIdentifier) },
            onAppHiddenOrShown: { [unowned self] in self.redrawHiddenApps() }
        )
        preview.start()
        smokeTest?.run()
    }

    func stop(because cause: FeatureStopCause) {
        featureSession.renew()

        workspace.stopObserving()
        preview.stop()
        dismissSwitcher()
    }

    func handle(type: CGEventType, event: CGEvent) -> Bool {
        if type == .keyDown {
            return handleKeyDown(event)
        }

        if type == .flagsChanged {
            handleModifiersChanged(event.flags)
        }

        return false
    }

    /// An open switcher would stay on screen: neither Esc nor the release of Cmd reaches it any more.
    func eventTapStopped() {
        dismissSwitcher()
    }

    func buildSettingsSections() -> AnyView {
        return AnyView(AppSwitcherSettingsView(settings: settings))
    }

    func settingsWindowChanged(_ window: NSWindow?) {
        preview.settingsWindowChanged(window)
    }

    func buildPopoverTile() -> AnyView? {
        return AnyView(BatchQuitTile(batchQuitStore: settings.batchQuitStore))
    }

    // MARK: workspace changes

    /// The open switcher's app list loses the app, and a window list of the app closes; a shown preview loads afresh. An opening has no
    /// list yet and loads one on the next turn; on windows, the frontmost app then may still be the one that quit, whose empty list closes
    /// the switcher without showing it.
    private func handleAppTermination(_ processIdentifier: pid_t) {
        preview.reloadIfShown()
        guard case .open(let list) = phase else { return }

        switch list.items {
        case .apps(let apps, _, _):
            guard let index = apps.firstIndex(where: { $0.processIdentifier == processIdentifier }) else { return }
            removeApp(at: index, from: list)
        case .windows(_, let app):
            if app.processIdentifier != processIdentifier { return }
            dismissSwitcher()
        }
    }

    /// Redraws the dimming once the app is really hidden or shown, whether it was our Cmd+H or done elsewhere.
    private func redrawHiddenApps() {
        if case .open(let list) = phase {
            panel.update(state: buildState(list))
        }
        preview.redrawIfShown()
    }

    // MARK: events

    /// Never does real work: macOS disables a tap whose callback is slow, and the keystroke then falls through to the Dock.
    private func handleKeyDown(_ event: CGEvent) -> Bool {
        let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
        let shortcut = getSwitcherShortcut(keyCode: keyCode, flags: event.flags, getCommandCharacter: getCommandCharacter)

        let isSwallowed = handlePress(shortcut, keyCode: keyCode, isRepeat: isAutorepeat(event))
        swallowedKeyCode = isSwallowed ? keyCode : nil

        return isSwallowed
    }

    /// Returns true when the press is swallowed:
    /// - from the switching shortcut until the switcher closes every press is, a switcher shortcut or not: passed on, Cmd+S would act on the
    ///   app behind the panel
    /// - once it has closed, the repeats of a key still held from then are: Cmd+Q quitting the only listed app closes the switcher, and its
    ///   repeats would quit the app then in front
    private func handlePress(_ shortcut: SwitcherShortcut?, keyCode: Int64, isRepeat: Bool) -> Bool {
        switch phase {
        case .closed:
            if isRepeatOfSwallowedPress(keyCode: keyCode, isRepeat: isRepeat) { return true }
            return handleShortcutWhileClosed(shortcut)
        case .opening(let opening):
            handleShortcutWhileOpening(shortcut, opening: opening)
            return true
        case .open(let list):
            guard let shortcut else { return true }
            if isIgnoredRepeat(shortcut, isRepeat: isRepeat) { return true }
            handleShortcutWhileOpen(shortcut, list: list)
            return true
        }
    }

    private func isRepeatOfSwallowedPress(keyCode: Int64, isRepeat: Bool) -> Bool {
        if !isRepeat { return false }
        return keyCode == swallowedKeyCode
    }

    private func isIgnoredRepeat(_ shortcut: SwitcherShortcut, isRepeat: Bool) -> Bool {
        if !isRepeat { return false }
        return !shortcut.repeatsWhileHeld
    }

    private func handleShortcutWhileClosed(_ shortcut: SwitcherShortcut?) -> Bool {
        switch shortcut {
        case .switchApps(let backward):
            requestOpening(listingWindows: false, backward: backward)
            return true
        case .switchWindows(let backward):
            requestOpening(listingWindows: true, backward: backward)
            return true
        default:
            return false
        }
    }

    /// Presses arriving before the panel is up only advance the selection it opens with; the other shortcuts do nothing, as nothing shows yet
    /// which app they would act on.
    private func handleShortcutWhileOpening(_ shortcut: SwitcherShortcut?, opening: SwitcherOpening) {
        switch shortcut {
        case .cancel:
            dismissSwitcher()
        case .switchApps(let backward), .switchWindows(let backward):
            opening.addPress(backward: backward)
        default:
            break
        }
    }

    /// Loads the list on the next turn of the main queue.
    private func requestOpening(listingWindows: Bool, backward: Bool) {
        let opening = SwitcherOpening(listsWindows: listingWindows)

        opening.addPress(backward: backward)
        phase = .opening(opening)
        switcherSession.renew()
        preview.suspend()

        switcherSession.runOnNextTurn { self.open(opening) }
    }

    /// The windows are the frontmost app's.
    private func open(_ opening: SwitcherOpening) {
        let list = opening.listsWindows ? listLoader.loadWindowList(of: workspace.getFrontmostApp()) : listLoader.loadAppList()
        if list.isEmpty {
            Logger.appSwitcher.notice("Switcher not shown: no \(opening.listsWindows ? "windows" : "apps", privacy: .public) to list")
            dismissSwitcher()
            return
        }

        let selectedList = list.advancing(by: getOpeningStep(opening, list: list))
        if opening.isCommandReleased {
            activateSelection(of: selectedList)
            return
        }

        showSwitcher(selectedList)
    }

    /// How far the presses move the selection from the first item. That is the frontmost app or window, unless the frontmost app is not
    /// listed: without a window, hidden by the filter or no regular app. Then the first item is already the app used before it, so the first
    /// forward press lands there; e.g. Tab, Tab -> 1 instead of 2.
    private func getOpeningStep(_ opening: SwitcherOpening, list: SwitcherList) -> Int {
        if opening.pendingAdvance <= 0 { return opening.pendingAdvance }
        if isFrontmostListed(list) { return opening.pendingAdvance }

        return opening.pendingAdvance - 1
    }

    private func isFrontmostListed(_ list: SwitcherList) -> Bool {
        switch list.items {
        case .windows:
            return true
        case .apps(let apps, _, _):
            let frontmostProcessIdentifier = workspace.getRecentlyActiveProcessIdentifiers().first
            return apps.contains { $0.processIdentifier == frontmostProcessIdentifier }
        }
    }

    /// The other list's switching shortcut does nothing, and neither do the app shortcuts while windows are listed.
    private func handleShortcutWhileOpen(_ shortcut: SwitcherShortcut, list: SwitcherList) {
        switch shortcut {
        case .switchApps(let backward):
            if !list.isListingWindows { showSelection(list.advancing(by: backward ? -1 : 1)) }
        case .switchWindows(let backward):
            if list.isListingWindows { showSelection(list.advancing(by: backward ? -1 : 1)) }
        case .selectNext:
            showSelection(list.advancing(by: 1))
        case .selectPrevious:
            showSelection(list.advancing(by: -1))
        case .selectRowAbove:
            showSelection(list.movingBetweenRows(up: true))
        case .selectRowBelow:
            showSelection(list.movingBetweenRows(up: false))
        case .cancel:
            dismissSwitcher()
        case .toggleWhitelisted where !list.isListingWindows:
            toggleSelectedAppWhitelisted(list)
        case .toggleFilter where !list.isListingWindows:
            switcherSession.runOnNextTurn { self.toggleFilter() }
        case .batchQuit where !list.isListingWindows:
            runBatchQuit()
        case .quit where !list.isListingWindows:
            quitSelectedApp(list)
        case .hide where !list.isListingWindows:
            hideSelectedApp(list)
        case .toggleWhitelisted, .toggleFilter, .batchQuit, .quit, .hide:
            break
        }
    }

    /// Does nothing on an app without a bundle identifier, which the whitelist cannot name.
    private func toggleSelectedAppWhitelisted(_ list: SwitcherList) {
        guard let bundleIdentifier = list.selectedApp.bundleIdentifier else { return }

        let listed = !settings.whitelistStore.isListed(bundleIdentifier)

        settings.whitelistStore.setListed(bundleIdentifier, listed)
        panel.update(state: buildState(list))
        showFeedback(listed ? .addedToWhitelist : .removedFromWhitelist)
    }

    /// Does nothing on Finder.
    private func quitSelectedApp(_ list: SwitcherList) {
        let app = list.selectedApp
        if !isQuittable(bundleIdentifier: app.bundleIdentifier) { return }

        app.terminate()
        showFeedback(.quittingApp(name: app.name))
    }

    /// A second press on a hidden app does nothing.
    private func hideSelectedApp(_ list: SwitcherList) {
        let app = list.selectedApp
        if app.isHidden { return }

        app.hide()
        showFeedback(.hidden)
    }

    /// On the next turn of the main queue, the quit running even if the switcher closes meanwhile; its feedback only while the switcher stays
    /// open.
    private func runBatchQuit() {
        let showQuitCount = switcherSession.guarding { (quitCount: Int) in self.panel.showFeedback(.quittingApps(count: quitCount)) }

        featureSession.runOnNextTurn { showQuitCount(self.workspace.runBatchQuit()) }
    }

    /// On the next turn of the main queue: showing it can grow the panel, an animation the tap callback must not wait on.
    private func showFeedback(_ feedback: SwitcherFeedback) {
        switcherSession.runOnNextTurn { self.panel.showFeedback(feedback) }
    }

    /// Releasing Cmd activates the selection; the release itself always reaches the focused app.
    private func handleModifiersChanged(_ modifiers: CGEventFlags) {
        if modifiers.contains(.maskCommand) { return }

        switch phase {
        case .closed:
            return
        case .opening(let opening):
            opening.releaseCommand()
        case .open(let list):
            activateSelection(of: list)
        }
    }

    // MARK: switching

    private func activateClickedCell(_ index: Int) {
        guard case .open(let list) = phase else { return }

        activateSelection(of: list.selecting(index))
    }

    /// Remembers the dragged width and re-wraps the cells to it on the spot. A drag outliving the panel, Cmd released mid-drag, is ignored.
    private func resizePanel(toWidth width: CGFloat) {
        guard case .open(let list) = phase else { return }

        settings.panelWidthStore.setWidth(width)
        let resizedList = list.rewrapping(cellsPerRow: listLoader.getCellsPerRow(for: list.items))
        phase = .open(resizedList)
        panel.resize(state: buildState(resizedList))
    }

    private func showSelection(_ list: SwitcherList) {
        phase = .open(list)
        panel.update(state: buildState(list))
    }

    /// The last app gone closes the switcher.
    private func removeApp(at index: Int, from list: SwitcherList) {
        let remainingList = list.removingApp(at: index)
        if remainingList.isEmpty {
            dismissSwitcher()
            return
        }

        phase = .open(remainingList)
        panel.removeApp(at: index, state: buildState(remainingList))
    }

    /// Keeps the selected app selected when it is still listed.
    private func toggleFilter() {
        guard case .open(let openList) = phase else { return }

        let selectedProcessIdentifier = openList.selectedApp.processIdentifier
        let whitelistStore = settings.whitelistStore

        whitelistStore.setFilterEnabled(!whitelistStore.isFilterEnabled)
        let list = listLoader.loadAppList()
        if list.isEmpty {
            dismissSwitcher()
            return
        }

        let selectedList = list.selectingApp(processIdentifier: selectedProcessIdentifier)
        phase = .open(selectedList)
        panel.show(state: buildState(selectedList), glassStore: settings.getGlassStore(listingWindows: false))
        panel.showFeedback(getFilterFeedback(selectedList))
    }

    /// What is listed now: with the filter on, every app still is while no whitelisted app has a window.
    private func getFilterFeedback(_ list: SwitcherList) -> SwitcherFeedback {
        if list.items.isWhitelistOnly { return .showingWhitelist }
        if settings.whitelistStore.isFilterEnabled { return .noWhitelistedApps }
        return .showingAllApps
    }

    /// Windows show their last thumbnail, or their app's icon, until a fresh one comes in.
    private func showSwitcher(_ list: SwitcherList) {
        phase = .open(list)
        panel.show(state: buildState(list), glassStore: settings.getGlassStore(listingWindows: list.isListingWindows))
        panel.showHintsAfterDelay()

        guard case .windows(let windows, _) = list.items else { return }
        thumbnailCache.refresh(of: windows, session: switcherSession) { self.redrawThumbnails() }
    }

    /// In the list as it is now; the selection may have moved since the capture started.
    private func redrawThumbnails() {
        guard case .open(let list) = phase else { return }

        panel.update(state: buildState(list))
    }

    private func buildState(_ list: SwitcherList) -> SwitcherState {
        return settings.buildState(list: list, thumbnails: thumbnailCache.thumbnails)
    }

    /// A window is raised on the next turn of the main queue: its accessibility round trips must stay out of the tap callback releasing Cmd.
    private func activateSelection(of list: SwitcherList) {
        switch list.items {
        case .windows(let windows, _):
            let window = windows[list.selectedIndex]
            featureSession.runOnNextTurn { window.bringToFront() }

            // Dismissal queues preview restoration after the window raise.
            dismissSwitcher()
        case .apps(let apps, _, _):
            dismissSwitcher()
            apps[list.selectedIndex].activate()
        }
    }

    /// Queues the preview's return.
    private func dismissSwitcher() {
        switcherSession.renew()
        phase = .closed
        panel.hide()

        switcherSession.runOnNextTurn { self.preview.resume() }
    }
}
