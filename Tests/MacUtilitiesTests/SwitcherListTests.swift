import AppKit
import Testing
@testable import MacUtilities

/// The list, its selection and the row arithmetic as pure values, and the loading of the apps from a fake workspace.
@MainActor
final class SwitcherListTests {
    private let workspace = SwitcherFakeWorkspace(itemCount: 5)
    private let testDefaults = TestDefaults()

    deinit {
        testDefaults.remove()
    }

    @Test(arguments: [(0, -1, 4), (0, 7, 2), (4, 1, 0), (2, -12, 0)])
    func advancingWrapsAroundBothEnds(selectedIndex: Int, step: Int, expected: Int) {
        #expect(buildAppList(cellsPerRow: 5).selecting(selectedIndex).advancing(by: step).selectedIndex == expected)
    }

    /// 5 items, 3 per row: the bottom row of 2 sits half a column in, under the gaps of the top row.
    @Test(arguments: [(1, false, 3), (2, false, 4), (0, false, 3), (3, true, 0), (4, true, 1), (0, true, 3), (4, false, 1)])
    func movingBetweenRowsPicksTheNearestDrawnCell(selectedIndex: Int, up: Bool, expected: Int) {
        #expect(buildAppList(cellsPerRow: 3).selecting(selectedIndex).movingBetweenRows(up: up).selectedIndex == expected)
    }

    @Test(arguments: [(1, 3, 1), (3, 1, 2), (2, 2, 2), (4, 4, 3)])
    func removingAppKeepsTheSelectionOnItsApp(selectedIndex: Int, removedIndex: Int, expectedIndex: Int) {
        let list = buildAppList(cellsPerRow: 5).selecting(selectedIndex)
        let selectedApp = list.selectedApp

        let remaining = list.removingApp(at: removedIndex)

        #expect(remaining.count == 4)
        #expect(remaining.selectedIndex == expectedIndex)
        if removedIndex != selectedIndex {
            #expect(remaining.selectedApp === selectedApp)
        }
    }

    @Test
    func removingTheOnlyAppLeavesAnEmptyList() {
        let list = SwitcherList(items: .apps([workspace.buildApp(index: 0)], whitelistOnly: true, badges: [:]), cellsPerRow: 1)

        let remaining = list.removingApp(at: 0)

        #expect(remaining.isEmpty)
        #expect(remaining.items.isWhitelistOnly)
    }

    @Test
    func selectingAppFallsBackToTheFirst() {
        let list = buildAppList(cellsPerRow: 5)

        #expect(list.selectingApp(processIdentifier: 3).selectedIndex == 3)
        #expect(list.selecting(2).selectingApp(processIdentifier: 99).selectedIndex == 0)
    }

    @Test
    func rewrappingKeepsItemsAndSelection() {
        let list = buildAppList(cellsPerRow: 5).selecting(3).rewrapping(cellsPerRow: 2)

        #expect(list.cellsPerRow == 2)
        #expect(list.selectedIndex == 3)
        #expect(list.count == 5)
    }

    // MARK: row width

    /// Icon cells are 68 wide with 5 between and 22 padding each side: a 1008 wide panel holds 13.3 of them.
    @Test
    func cellsPerRowIsNearestThePanelWidth() {
        #expect(iconCellMetrics.getCellsPerRow(itemCount: 3, panelWidth: 1008, screenSize: NSSize(width: 1440, height: 900)) == 13)
        #expect(iconCellMetrics.getCellsPerRow(itemCount: 3, panelWidth: 1008 + 36, screenSize: NSSize(width: 1440, height: 900)) == 14)
    }

    @Test
    func cellsPerRowIsHeldBetweenOneAndTheScreenWidth() {
        #expect(iconCellMetrics.getCellsPerRow(itemCount: 3, panelWidth: -400, screenSize: NSSize(width: 1440, height: 900)) == 1)
        #expect(iconCellMetrics.getCellsPerRow(itemCount: 3, panelWidth: 5000, screenSize: NSSize(width: 1440, height: 900)) == 19)
    }

    /// Window cells are 245 x 182: on a 600 high screen 2 rows fit under the hint band, so 7 windows need 4 per row, more than the width asks.
    @Test
    func cellsPerRowGrowsWhenTheRowsWouldRunPastTheScreen() {
        #expect(windowCellMetrics.getCellsPerRow(itemCount: 7, panelWidth: 300, screenSize: NSSize(width: 1440, height: 600)) == 4)
    }

    // MARK: loading

    @Test
    func loadsTrackedAppsThenUntrackedOnes() {
        let loader = buildLoader(defaults: testDefaults.buildUserDefaults())
        workspace.recentProcessIdentifiers = [3, 99, 1] // 99 is no regular app, such as a menu bar app

        let list = loader.loadAppList()

        #expect(getBundleIdentifiers(list) == ["test.app.3", "test.app.1", "test.app.0", "test.app.2", "test.app.4"])
        #expect(!list.items.isWhitelistOnly)
        #expect(list.selectedIndex == 0)
    }

    @Test
    func filterListsOnlyWhitelistedApps() {
        let defaults = testDefaults.buildUserDefaults()
        let whitelistStore = WhitelistStore(defaults: defaults)
        whitelistStore.setListed("test.app.2", true)
        whitelistStore.setFilterEnabled(true)

        let list = buildLoader(defaults: defaults).loadAppList()

        #expect(getBundleIdentifiers(list) == ["test.app.2"])
        #expect(list.items.isWhitelistOnly)
    }

    @Test
    func loadsEachInstanceOfAnAppAtItsOwnRecency() {
        let secondInstance = workspace.buildApp(index: 5)
        secondInstance.bundleIdentifier = "test.app.1"
        workspace.runningApps.append(secondInstance)
        workspace.recentProcessIdentifiers = [5, 3, 1]

        let list = buildLoader(defaults: testDefaults.buildUserDefaults()).loadAppList()

        #expect(getProcessIdentifiers(list) == [5, 3, 1, 0, 2, 4])
    }

    @Test
    func filterListsWhitelistedAppThatIsUntracked() {
        let defaults = testDefaults.buildUserDefaults()
        let whitelistStore = WhitelistStore(defaults: defaults)
        whitelistStore.setListed("test.app.1", true)
        whitelistStore.setFilterEnabled(true)
        workspace.recentProcessIdentifiers = [2, 0]

        let list = buildLoader(defaults: defaults).loadAppList()

        #expect(getBundleIdentifiers(list) == ["test.app.1"])
        #expect(list.items.isWhitelistOnly)
    }

    @Test
    func filterListsEveryAppWhileNoWhitelistedOneIsRunning() {
        let defaults = testDefaults.buildUserDefaults()
        let whitelistStore = WhitelistStore(defaults: defaults)
        whitelistStore.setListed("not.running", true)
        whitelistStore.setFilterEnabled(true)

        let list = buildLoader(defaults: defaults).loadAppList()

        #expect(list.count == 5)
        #expect(!list.items.isWhitelistOnly)
    }

    /// Such as an app started by swift run: listed like any other, but the whitelist cannot name it.
    @Test
    func appWithoutBundleIdentifierIsListedUnlessFiltered() {
        let defaults = testDefaults.buildUserDefaults()
        let whitelistStore = WhitelistStore(defaults: defaults)
        workspace.runningApps[1].bundleIdentifier = nil
        whitelistStore.setListed("test.app.2", true)

        #expect(getProcessIdentifiers(buildLoader(defaults: defaults).loadAppList()) == [0, 1, 2, 3, 4])

        whitelistStore.setFilterEnabled(true)
        #expect(getProcessIdentifiers(buildLoader(defaults: defaults).loadAppList()) == [2])
    }

    @Test
    func rowWidthFollowsTheRememberedPanelWidth() {
        let defaults = testDefaults.buildUserDefaults()
        PanelWidthStore(defaults: defaults).setWidth(44 + 2 * 68 + 5)

        let list = buildLoader(defaults: defaults).loadAppList()

        #expect(list.cellsPerRow == 2)
    }

    // MARK: Dock badges

    /// test.app.1 and test.app.3 have no badged Dock item, and a Dock item of an app that is not running matches nothing.
    @Test
    func loadsEachAppsDockBadgeByBundleURL() {
        workspace.dockBadges = [
            getBundleURL(ofAppAt: 0): "3",
            getBundleURL(ofAppAt: 2): "•",
            getBundleURL(ofAppAt: 4): "12",
            URL(fileURLWithPath: "/Applications/Not Running.app", isDirectory: true): "9",
        ]

        let list = buildLoader(defaults: testDefaults.buildUserDefaults()).loadAppList()

        #expect(list.appBadges == [0: "3", 2: "•", 4: "12"])
        #expect(workspace.dockBadgeQueryCount == 1)
    }

    @Test
    func eachInstanceOfAnAppGetsItsBundlesBadge() {
        let secondInstance = workspace.buildApp(index: 5)
        secondInstance.bundleIdentifier = "test.app.1"
        secondInstance.bundleURL = getBundleURL(ofAppAt: 1)
        workspace.runningApps.append(secondInstance)
        workspace.dockBadges = [getBundleURL(ofAppAt: 1): "2"]

        let list = buildLoader(defaults: testDefaults.buildUserDefaults()).loadAppList()

        #expect(list.appBadges == [1: "2", 5: "2"])
    }

    @Test
    func filteredListHasTheListedAppsBadges() {
        let defaults = testDefaults.buildUserDefaults()
        let whitelistStore = WhitelistStore(defaults: defaults)
        whitelistStore.setListed("test.app.2", true)
        whitelistStore.setFilterEnabled(true)
        workspace.dockBadges = [getBundleURL(ofAppAt: 0): "3", getBundleURL(ofAppAt: 2): "•"]

        let list = buildLoader(defaults: defaults).loadAppList()

        #expect(list.appBadges == [2: "•"])
    }

    @Test
    func badgesSwitchedOffDoNotAskTheDock() {
        let defaults = testDefaults.buildUserDefaults()
        DockBadgeStore(defaults: defaults).setShowsBadges(false)
        workspace.dockBadges = [getBundleURL(ofAppAt: 0): "3"]

        let list = buildLoader(defaults: defaults).loadAppList()

        #expect(list.appBadges.isEmpty)
        #expect(workspace.dockBadgeQueryCount == 0, "Switched-off badges read the Dock")
    }

    @Test
    func windowListDoesNotAskTheDock() {
        workspace.dockBadges = [getBundleURL(ofAppAt: 0): "3"]

        let list = buildLoader(defaults: testDefaults.buildUserDefaults()).loadWindowList(of: workspace.runningApps[0])

        #expect(list.appBadges.isEmpty)
        #expect(workspace.dockBadgeQueryCount == 0, "Listing windows read the Dock")
    }

    @Test
    func removingAnAppTakesItsBadgeAlong() {
        let list = SwitcherList(items: .apps(workspace.runningApps, whitelistOnly: false, badges: [0: "3", 1: "5", 2: "•"]), cellsPerRow: 5)

        #expect(list.removingApp(at: 1).appBadges == [0: "3", 2: "•"])
    }

    // MARK: helpers

    private func getBundleURL(ofAppAt index: Int) -> URL {
        return URL(fileURLWithPath: "/Applications/Test \(index).app", isDirectory: true)
    }

    private func buildAppList(cellsPerRow: Int) -> SwitcherList {
        return SwitcherList(items: .apps(workspace.runningApps, whitelistOnly: false, badges: [:]), cellsPerRow: cellsPerRow)
    }

    private func buildLoader(defaults: UserDefaults) -> SwitcherListLoader {
        return SwitcherListLoader(workspace: workspace, screen: SwitcherFakeScreen(), whitelistStore: WhitelistStore(defaults: defaults),
                                  panelWidthStore: PanelWidthStore(defaults: defaults), dockBadgeStore: DockBadgeStore(defaults: defaults))
    }

    private func getBundleIdentifiers(_ list: SwitcherList) -> [String?] {
        guard case .apps(let apps, _, _) = list.items else { return [] }
        return apps.map { $0.bundleIdentifier }
    }

    private func getProcessIdentifiers(_ list: SwitcherList) -> [pid_t] {
        guard case .apps(let apps, _, _) = list.items else { return [] }
        return apps.map { $0.processIdentifier }
    }
}
