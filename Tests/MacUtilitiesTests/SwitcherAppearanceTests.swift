import AppKit
import Testing
@testable import MacUtilities

/// The panel's real views: look changes reuse the content, cells and images, and the preview is placed beside the settings window at its
/// final size. The real panel runs as SwitcherTestGlassPanel and the rest draws into SwitcherPanelContent, so no window is ordered onto the
/// screen.
@MainActor @Suite(.serialized)
final class SwitcherAppearanceTests {
    struct PlacementScenario: CustomTestStringConvertible, Sendable {
        let name: String
        let settingsFrame: NSRect
        let screenFrame: NSRect
        let expectedOrigin: NSPoint

        var testDescription: String { name }
    }

    nonisolated static let screenFrame = NSRect(x: 0, y: 0, width: 1440, height: 900)
    nonisolated static let placementScenarios = [
        PlacementScenario(name: "right", settingsFrame: NSRect(x: 360, y: 180, width: 720, height: 540),
                          screenFrame: screenFrame, expectedOrigin: NSPoint(x: 1092, y: 400)),
        PlacementScenario(name: "left", settingsFrame: NSRect(x: 1000, y: 180, width: 400, height: 540),
                          screenFrame: screenFrame, expectedOrigin: NSPoint(x: 788, y: 400)),
        PlacementScenario(name: "below", settingsFrame: NSRect(x: 100, y: 500, width: 1240, height: 300),
                          screenFrame: screenFrame, expectedOrigin: NSPoint(x: 620, y: 388)),
        PlacementScenario(name: "above", settingsFrame: NSRect(x: 100, y: 100, width: 1240, height: 400),
                          screenFrame: screenFrame, expectedOrigin: NSPoint(x: 620, y: 512)),
        PlacementScenario(name: "clamp-vertical", settingsFrame: NSRect(x: 360, y: 850, width: 720, height: 300),
                          screenFrame: screenFrame, expectedOrigin: NSPoint(x: 1092, y: 800)),
        PlacementScenario(name: "clamp-horizontal", settingsFrame: NSRect(x: -3000, y: 500, width: 4440, height: 300),
                          screenFrame: screenFrame, expectedOrigin: NSPoint(x: 0, y: 388)),
        PlacementScenario(name: "nonzero-screen-origin", settingsFrame: NSRect(x: -1240, y: 380, width: 720, height: 540),
                          screenFrame: NSRect(x: -1600, y: 200, width: 1440, height: 900), expectedOrigin: NSPoint(x: -508, y: 600)),
        PlacementScenario(name: "no-exterior-space", settingsFrame: screenFrame,
                          screenFrame: screenFrame, expectedOrigin: screenFrame.origin),
    ]

    private let defaults = TestDefaults()
    private let workspace = SwitcherFakeWorkspace(itemCount: 0)
    private let panelGlass: GlassStore
    private let cardGlass: GlassStore

    init() {
        _ = NSApplication.shared.setActivationPolicy(.prohibited)
        panelGlass = GlassStore(keyPrefix: "panelGlass", defaultDarkness: defaultGlassDarkness, defaults: defaults.buildUserDefaults())
        cardGlass = GlassStore(keyPrefix: "cardGlass", defaultDarkness: defaultCardDarkness, defaults: defaults.buildUserDefaults())
    }

    deinit {
        defaults.remove()
    }

    // MARK: glass

    /// On the panel, as the preview shows it: only the preview's look changes while it is shown.
    @Test(arguments: [false, true])
    func darknessReusesAllViews(listingWindows: Bool) throws {
        let panel = SwitcherTestGlassPanel()
        let state = buildState(listingWindows: listingWindows, cardGlass: cardGlass)
        panel.showPreview(state: state, glassStore: panelGlass, beside: buildSettingsWindow())
        let glass = try getGlass(of: panel)
        let container = try #require(glass.contentView)
        let cells = getCells(in: container)
        #expect(cells.count == 2, "Panel did not build the initial cells")

        for step in 0..<20 {
            panelGlass.setDarkness(CGFloat(step) / 40)
            panel.updateGlass(state: state, glassStore: panelGlass)

            #expect(panel.contentView === glass, "Darkness change replaced the glass")
            #expect(try #require(glass.tintColor).alphaComponent == panelGlass.darkness, "Darkness change was not applied")
            expectSameViews(glass: glass, container: container, cells: cells)
        }
    }

    /// The panel shows the new glass the content moved into, and tells AppKit it has the active appearance only while Clear.
    @Test(arguments: [false, true])
    func frostedReusesContentAndCells(listingWindows: Bool) throws {
        let panel = SwitcherTestGlassPanel()
        let state = buildState(listingWindows: listingWindows, cardGlass: cardGlass)
        panel.showPreview(state: state, glassStore: panelGlass, beside: buildSettingsWindow())
        let container = try #require(getGlass(of: panel).contentView)
        let cells = getCells(in: container)
        #expect(panel._hasActiveAppearance(), "Clear panel did not ask for the active appearance")

        for frosted in [true, false, true] {
            let previousGlass = try #require(panel.contentView)
            panelGlass.setFrosted(frosted)
            panel.updateGlass(state: state, glassStore: panelGlass)
            let glass = try getGlass(of: panel)

            #expect(glass !== previousGlass, "Frosted change did not show a new effect wrapper")
            #expect(panel._hasActiveAppearance() == !frosted, "Frosted appearance did not change")
            #expect(try #require(glass.tintColor).alphaComponent == panelGlass.darkness, "Frosted change lost the tint")
            expectSameViews(glass: glass, container: container, cells: cells)
        }
    }

    // MARK: cards

    @Test(arguments: [false, true])
    func cardDarknessReusesCardAndImage(listingWindows: Bool) throws {
        let cardViews = try buildCardViews(listingWindows: listingWindows)
        let content = cardViews.content

        for step in 0..<20 {
            cardGlass.setDarkness(CGFloat(step) / 40)
            content.updateGlass(state: cardViews.state, glassStore: panelGlass)

            #expect(content.glass === cardViews.glass, "Card darkness replaced panel glass")
            expectSameViews(glass: content.glass, container: cardViews.container, cells: cardViews.cells)
            #expect(try getElement(cardViews.cell.subviews, at: 0) === cardViews.card, "Card darkness replaced the card")
            #expect(try getElement(cardViews.card.subviews, at: 1) === cardViews.tint, "Card darkness replaced the tint")
            let tintColor = try #require(cardViews.tint.layer?.backgroundColor.flatMap { NSColor(cgColor: $0) }, "The card tint has no color")
            #expect(tintColor.alphaComponent == cardGlass.darkness, "Card darkness was not applied")
            #expect(cardViews.imageView.image === cardViews.image, "Card darkness lost the image")
            #expect(try #require(cardViews.border.layer).borderWidth == selectedCardBorderWidth, "Card darkness lost the selection")
        }
    }

    @Test(arguments: [false, true])
    func cardLookReusesCardAndImage(listingWindows: Bool) throws {
        let cardViews = try buildCardViews(listingWindows: listingWindows)

        for frosted in [true, false, true] {
            cardGlass.setFrosted(frosted)
            cardViews.content.updateGlass(state: cardViews.state, glassStore: panelGlass)

            #expect(try getElement(cardViews.card.subviews, at: 0) === cardViews.blur, "Card look replaced the blur")
            #expect(cardViews.blur.isHidden == !frosted, "Card look did not update the blur")
            #expect(cardViews.blur.state == .active, "Card blur lost its active state")
            #expect(cardViews.imageView.image === cardViews.image, "Card look lost the image")
            expectSameViews(glass: cardViews.content.glass, container: cardViews.container, cells: cardViews.cells)
        }
    }

    @Test(arguments: [false, true])
    func cardsToggleReusesCellAndImage(listingWindows: Bool) throws {
        let cardViews = try buildCardViews(listingWindows: listingWindows)
        let content = cardViews.content

        content.updateGlass(state: buildState(listingWindows: listingWindows, cardGlass: nil), glassStore: panelGlass)
        #expect(cardViews.card.isHidden, "Cards-off left the card visible")
        #expect(cardViews.imageView.image === cardViews.image, "Cards-off lost the image")

        content.updateGlass(state: cardViews.state, glassStore: panelGlass)
        #expect(!cardViews.card.isHidden, "Cards-on did not show the card")
        #expect(cardViews.imageView.image === cardViews.image, "Cards-on lost the image")
        #expect(try #require(cardViews.border.layer).borderWidth == selectedCardBorderWidth, "Cards-on lost the selection")
        expectSameViews(glass: content.glass, container: cardViews.container, cells: cardViews.cells)
    }

    @Test(arguments: [false, true])
    func selectionMovesBetweenCards(listingWindows: Bool) throws {
        let cardViews = try buildCardViews(listingWindows: listingWindows)

        cardViews.content.update(state: buildState(listingWindows: listingWindows, cardGlass: cardGlass, selectedIndex: 1))

        #expect(try #require(cardViews.border.layer).borderWidth == cardBorderWidth, "Previous card kept the selected border")
        let selectedBorder = try getElement(getElement(cardViews.cells, at: 1).card.subviews, at: 2)
        #expect(try #require(selectedBorder.layer).borderWidth == selectedCardBorderWidth, "New selection did not get its border")
    }

    // MARK: openings

    @Test
    func newOpeningBuildsNewModeContent() throws {
        let content = SwitcherPanelContent(isMotionReduced: { false })

        content.rebuild(state: buildState(listingWindows: true, cardGlass: nil), glassStore: panelGlass, pixelScale: 1, showsHintsAtOnce: false)
        let windowContainer = try #require(content.glass?.contentView)
        content.hideHintBand()
        content.rebuild(state: buildState(listingWindows: false, cardGlass: nil), glassStore: panelGlass, pixelScale: 1, showsHintsAtOnce: false)
        let appContainer = try #require(content.glass?.contentView)

        #expect(appContainer !== windowContainer, "New opening reused the old mode's content")
        #expect(getCells(in: appContainer).allSatisfy { $0 is IconCellView }, "New opening kept window cells")
    }

    @Test
    func dimmingRefreshesExistingIcons() throws {
        let apps = [workspace.buildApp(index: 0), workspace.buildApp(index: 1)]
        apps[0].isHidden = true
        let content = SwitcherPanelContent(isMotionReduced: { false })
        content.rebuild(state: buildState(apps: apps, dimHiddenApps: true, whitelisted: []), glassStore: panelGlass, pixelScale: 1, showsHintsAtOnce: false)
        let container = try #require(content.glass?.contentView)
        let cells = getCells(in: container)
        let hiddenCell = try #require(getElement(cells, at: 0) as? IconCellView)
        let visibleCell = try #require(getElement(cells, at: 1) as? IconCellView)
        #expect(hiddenCell.icon.alphaValue == 0.4, "Hidden icon did not start dimmed")

        for dimHiddenApps in [false, true, false] {
            let state = buildState(apps: apps, dimHiddenApps: dimHiddenApps, whitelisted: Set(apps.compactMap { $0.bundleIdentifier }))
            content.updateGlass(state: state, glassStore: panelGlass)

            #expect(hiddenCell.icon.alphaValue == (dimHiddenApps ? 0.4 : 1), "Appearance change did not refresh hidden icon opacity")
            #expect(visibleCell.icon.alphaValue == 1, "Appearance change dimmed a visible app")
            #expect(!hiddenCell.dot.isHidden, "Appearance change lost the whitelist marker")
            expectSameViews(glass: content.glass, container: container, cells: cells)
        }
    }

    // MARK: shortcut hints

    /// Cmd+Q does nothing on Finder, nor Cmd+W on an app without a bundle identifier.
    @Test(arguments: [("test.app.0", ["Add to Whitelist", "Quit"]), ("com.apple.finder", ["Add to Whitelist"]), (nil, ["Quit"])] as [(String?, Set<String>)])
    func hintsLeaveOutWhatDoesNothing(bundleIdentifier: String?, expected: Set<String>) throws {
        let apps = (0..<12).map { workspace.buildApp(index: $0) } // wide enough for every hint
        apps[0].bundleIdentifier = bundleIdentifier
        let content = SwitcherPanelContent(isMotionReduced: { false })
        content.rebuild(state: buildState(apps: apps, dimHiddenApps: true, whitelisted: []), glassStore: panelGlass, pixelScale: 1, showsHintsAtOnce: true)

        let container = try #require(content.glass?.contentView)
        let hintBand = try #require(container.subviews.first { $0 is HintBandView }, "The content built no hint band")
        let texts = getTexts(in: hintBand)

        #expect(Set(texts).intersection(["Add to Whitelist", "Quit"]) == expected, "Wrong hints: \(texts)")
        #expect(texts.contains("Batch Quit") && texts.contains("Cancel"), "The other hints are missing: \(texts)")
    }

    // MARK: Dock badges

    /// In the plain and the card layout, with the whitelist filter on and off: a badged app's cell has the capsule with the Dock's text at its
    /// icon's top right, clear of the whitelist dot and the name band; an app without a badge has none.
    @Test(arguments: [false, true], [false, true])
    func badgedAppsShowTheirDockBadge(showsCards: Bool, whitelistOnly: Bool) throws {
        let apps = (0..<3).map { workspace.buildApp(index: $0) }
        let content = SwitcherPanelContent(isMotionReduced: { false })
        let state = buildState(apps: apps, appBadges: [0: "•", 2: "12"], cardGlass: showsCards ? cardGlass : nil, whitelistOnly: whitelistOnly)
        content.rebuild(state: state, glassStore: panelGlass, pixelScale: 1, showsHintsAtOnce: false)

        let circleCell = try getIconCell(in: content, at: 0)
        let unbadgedCell = try getIconCell(in: content, at: 1)
        let capsuleCell = try getIconCell(in: content, at: 2)
        let circle = try getDockBadge(in: circleCell)
        let capsule = try getDockBadge(in: capsuleCell)

        #expect(try getText(of: circle) == "•", "Wrong badge text")
        #expect(try getText(of: capsule) == "12", "Wrong badge text")
        #expect(unbadgedCell.subviews.allSatisfy { !($0 is DockBadgeView) }, "An app without a badge shows one")
        #expect(circle.frame.width == circle.frame.height, "One character is not a circle")
        #expect(capsule.frame.width > capsule.frame.height, "Two characters did not widen the badge")
        for (cell, badge) in [(circleCell, circle), (capsuleCell, capsule)] {
            #expect(!badge.isHidden && badge.alphaValue == 1, "Badge is not visible")
            #expect(cell.subviews.last === badge, "Badge is drawn below the icon")
            #expect(badge.layer?.backgroundColor == NSColor.systemRed.cgColor, "Badge is not red")
            #expect(try getLabel(of: badge).textColor == .white, "Badge text is not white")
            #expect(circleCell.bounds.contains(badge.frame), "Badge leaves its cell")
            #expect(badge.frame.maxX == iconCardFrameInCell.maxX && badge.frame.maxY == iconCardFrameInCell.maxY, "Badge is not at the icon's top right")
            #expect(!badge.frame.intersects(circleCell.dot.frame), "Badge covers the whitelist dot")
            #expect(badge.frame.minY > nameBandHeight, "Badge reaches into the name band")
        }
    }

    @Test
    func longBadgeTextIsTruncated() throws {
        let app = workspace.buildApp(index: 0)
        let content = SwitcherPanelContent(isMotionReduced: { false })
        content.rebuild(state: buildState(apps: [app], appBadges: [0: "1234567890"], cardGlass: nil, whitelistOnly: false), glassStore: panelGlass, pixelScale: 1,
                        showsHintsAtOnce: false)
        let cell = try getIconCell(in: content, at: 0)
        let badge = try getDockBadge(in: cell)
        let label = try #require(badge.subviews.first as? NSTextField)

        #expect(badge.frame.width == dockBadgeMaxWidth, "Long text widened the badge past its maximum")
        #expect(label.fittingSize.width > label.frame.width, "Long text fits, so nothing is truncated")
        #expect(label.lineBreakMode == .byTruncatingTail, "Long text is cut off without an ellipsis")
    }

    /// With only the whitelist listed, an app taken off it turns gray, but its badge stays red: the count is still true.
    @Test
    func badgeStaysRedOnAGrayIcon() throws {
        let apps = [workspace.buildApp(index: 0), workspace.buildApp(index: 1)]
        let content = SwitcherPanelContent(isMotionReduced: { false })
        content.rebuild(state: buildState(apps: apps, appBadges: [0: "3"], cardGlass: nil, whitelistOnly: true, whitelisted: ["test.app.1"]),
                        glassStore: panelGlass, pixelScale: 1, showsHintsAtOnce: false)
        let cell = try getIconCell(in: content, at: 0)
        let badge = try getDockBadge(in: cell)

        #expect(!cell.icon.contentFilters.isEmpty, "Icon taken off the whitelist is not gray")
        #expect(badge.contentFilters.isEmpty, "Badge turned gray with its icon")
        #expect(badge.layer?.backgroundColor == NSColor.systemRed.cgColor, "Badge is not red")
        #expect(!badge.isHidden && badge.alphaValue == 1, "Badge is not visible")
    }

    /// The badge dims with its hidden app's icon, and comes back with it.
    @Test
    func badgeDimsWithItsHiddenApp() throws {
        let app = workspace.buildApp(index: 0)
        app.isHidden = true
        let content = SwitcherPanelContent(isMotionReduced: { false })
        content.rebuild(state: buildState(apps: [app], appBadges: [0: "3"], cardGlass: nil, whitelistOnly: false), glassStore: panelGlass, pixelScale: 1,
                        showsHintsAtOnce: false)
        let cell = try getIconCell(in: content, at: 0)
        let badge = try getDockBadge(in: cell)
        #expect(badge.alphaValue == hiddenIconAlpha, "Badge of a hidden app is not dimmed")

        app.isHidden = false
        content.update(state: buildState(apps: [app], appBadges: [0: "3"], cardGlass: nil, whitelistOnly: false))

        #expect(badge.alphaValue == 1, "Badge stayed dimmed after its app was shown")
    }

    // MARK: preview placement

    @Test(arguments: placementScenarios)
    func previewPlacement(_ scenario: PlacementScenario) {
        let frame = getPreviewFrame(contentSize: NSSize(width: 200, height: 100), settingsFrame: scenario.settingsFrame, screenFrame: scenario.screenFrame)

        #expect(frame.origin == scenario.expectedOrigin, "Wrong preview position")
        #expect(scenario.screenFrame.contains(frame), "Preview escaped the visible screen")
        if scenario.name != "no-exterior-space" {
            #expect(!frame.intersects(scenario.settingsFrame), "Preview covered settings")
        }
    }

    /// Shown beside the settings window at the size of its content, then following the window with the same views.
    @Test(arguments: [false, true])
    func previewPanelFollowsSettings(listingWindows: Bool) throws {
        let settingsWindow = buildSettingsWindow()
        let screenFrame = settingsWindow.screen!.visibleFrame
        let previewPanel = SwitcherTestGlassPanel()
        previewPanel.showPreview(state: buildState(listingWindows: listingWindows, cardGlass: cardGlass, itemCount: listingWindows ? 1 : 2),
                                 glassStore: panelGlass, beside: settingsWindow)
        let glass = try getGlass(of: previewPanel)
        let container = try #require(glass.contentView)
        let cells = getCells(in: container)
        let originalSize = previewPanel.frame.size

        #expect(previewPanel.isVisible, "Preview was not ordered in")
        #expect(originalSize == container.frame.size, "Preview was not sized to its content")
        expectFrame(previewPanel.frame, near: getPreviewFrame(contentSize: originalSize, settingsFrame: settingsWindow.frame, screenFrame: screenFrame),
                    "Preview was placed before it had its content's size")
        #expect(!previewPanel.frame.intersects(settingsWindow.frame), "Native preview covered settings controls")

        settingsWindow.setFrameOrigin(NSPoint(x: 600, y: 100))
        previewPanel.positionPreview(beside: settingsWindow)

        expectFrame(previewPanel.frame, near: getPreviewFrame(contentSize: originalSize, settingsFrame: settingsWindow.frame, screenFrame: screenFrame),
                    "Native preview did not follow settings")
        #expect(!previewPanel.frame.intersects(settingsWindow.frame), "Moved native preview covered settings controls")
        #expect(previewPanel.frame.size == originalSize, "Repositioning changed preview size")
        #expect(previewPanel.contentView === glass, "Repositioning replaced the glass")
        expectSameViews(glass: glass, container: container, cells: cells)
        #expect(!settingsWindow.isVisible, "Placement tests presented a settings window")
        previewPanel.hide()
    }

    /// Fullscreen settings or settings filling the lower part of the screen; either way the preview's hint band is in it when it is placed,
    /// and it does not grow once the switcher's hints would have come in. All four previews wait out the hints together.
    @Test
    func previewIncludesHints() async throws {
        var shownPreviews: [(panel: SwitcherTestGlassPanel, settingsWindow: NSWindow, frame: NSRect, placement: String)] = []
        for listingWindows in [false, true] {
            for placement in ["fullscreen", "above"] {
                let settingsWindow = buildSettingsWindow()
                let visibleFrame = settingsWindow.screen!.visibleFrame
                settingsWindow.setFrame(placement == "fullscreen" ? visibleFrame : NSRect(
                    x: visibleFrame.minX, y: visibleFrame.minY + 100,
                    width: visibleFrame.width, height: visibleFrame.height / 3
                ), display: false)
                let previewPanel = SwitcherTestGlassPanel()

                previewPanel.showPreview(state: buildState(listingWindows: listingWindows, cardGlass: nil, itemCount: 2), glassStore: panelGlass,
                                         beside: settingsWindow)
                let container = try #require(getGlass(of: previewPanel).contentView)
                let hintBand = try #require(container.subviews.first { $0 is HintBandView }, "Preview built no hint band")
                #expect(container.bounds.contains(hintBand.frame), "Preview did not reserve the hint band before placement")
                shownPreviews.append((previewPanel, settingsWindow, previewPanel.frame, placement))
            }
        }

        try await Task.sleep(for: .seconds(hintDelay + hintFadeDuration + 0.1))

        for preview in shownPreviews {
            #expect(preview.panel.frame == preview.frame, "Preview grew after being positioned")
            #expect(preview.settingsWindow.screen!.visibleFrame.contains(preview.panel.frame), "Preview hints extended below the visible screen")
            if preview.placement == "above" {
                #expect(!preview.panel.frame.intersects(preview.settingsWindow.frame), "Preview hints overlapped settings")
            }
            preview.panel.hide()
        }
    }

    // MARK: panel frame during animations

    /// An app quitting while the hint band grows, or the band growing while a quit app's cell goes: either way the panel ends up around the
    /// remaining apps and the band, its top edge and its middle where they were.
    @Test(arguments: [false, true])
    func overlappingAnimationsEndAtTheFullFrame(growsFirst: Bool) async throws {
        let apps = (0..<3).map { workspace.buildApp(index: $0) }
        let panel = SwitcherTestGlassPanel()
        panel.show(state: buildState(apps: apps, dimHiddenApps: true, whitelisted: []), glassStore: panelGlass)
        let openingFrame = panel.frame
        let remainingState = buildState(apps: Array(apps.dropLast()), dimHiddenApps: true, whitelisted: [])

        if growsFirst {
            panel.showFeedback(.hidden)
            panel.removeApp(at: 2, state: remainingState)
        } else {
            panel.removeApp(at: 2, state: remainingState)
            panel.showFeedback(.hidden)
        }

        let width = openingFrame.width - iconCellMetrics.cellSize.width - itemSpacing
        let height = openingFrame.height + iconCellMetrics.hintBandHeight
        let expectedFrame = NSRect(x: openingFrame.midX - width / 2, y: openingFrame.maxY - height, width: width, height: height)
        try await waitForOutsideEvent { isFrame(panel.frame, near: expectedFrame) }
        panel.hide()
    }

    /// Cmd+F or an edge drag while a quit app's cell goes: the panel takes its new frame at once, and the animation, which has ended once it takes
    /// the cell away, does not move it on.
    @Test(arguments: [false, true])
    func newFrameEndsARunningAnimation(resizes: Bool) async throws {
        let apps = (0..<3).map { workspace.buildApp(index: $0) }
        let panel = SwitcherTestGlassPanel()
        panel.show(state: buildState(apps: apps, dimHiddenApps: true, whitelisted: []), glassStore: panelGlass)
        let container = try #require(getGlass(of: panel).contentView)
        let leavingCell = try getElement(getCells(in: container), at: 2)
        panel.removeApp(at: 2, state: buildState(apps: Array(apps.dropLast()), dimHiddenApps: true, whitelisted: []))

        if resizes {
            panel.resize(state: buildState(apps: Array(apps.dropLast()), dimHiddenApps: true, whitelisted: [], cellsPerRow: 1))
        } else {
            panel.show(state: buildState(apps: [apps[0]], dimHiddenApps: true, whitelisted: []), glassStore: panelGlass)
        }
        let newFrame = panel.frame
        #expect(newFrame.width == 2 * horizontalPadding + iconCellMetrics.cellSize.width, "The panel did not take its new width at once")

        try await waitForOutsideEvent { !container.subviews.contains(leavingCell) }
        #expect(panel.frame == newFrame, "The running animation moved the panel on")
        panel.hide()
    }

    // MARK: Reduce Motion

    /// Under it the panel has its new frame as soon as it is asked to grow for the feedback or shrink around the remaining apps; without it, it is
    /// still where it was, about to slide.
    @Test(arguments: [false, true], [false, true])
    func panelSlidesUnlessMotionIsReduced(isMotionReduced: Bool, removesApp: Bool) async throws {
        let apps = (0..<3).map { workspace.buildApp(index: $0) }
        let panel = SwitcherTestGlassPanel(isMotionReduced: isMotionReduced)
        panel.show(state: buildState(apps: apps, dimHiddenApps: true, whitelisted: []), glassStore: panelGlass)
        let openingFrame = panel.frame
        let container = try #require(getGlass(of: panel).contentView)

        if removesApp {
            panel.removeApp(at: 2, state: buildState(apps: Array(apps.dropLast()), dimHiddenApps: true, whitelisted: []))
        } else {
            panel.showFeedback(.hidden)
        }

        let hasNewSize = removesApp ? panel.frame.width < openingFrame.width : panel.frame.height > openingFrame.height
        #expect(hasNewSize == isMotionReduced, "The panel \(hasNewSize ? "jumped" : "slid")")
        if removesApp && isMotionReduced {
            await letMainQueueRun()
            #expect(getCells(in: container).count == 2, "The quit app's cell stayed")
        }
        panel.hide()
    }

    /// Its frame is the new one at once either way; the slide is an animation of its layer.
    @Test(arguments: [false, true])
    func highlightSlidesUnlessMotionIsReduced(isMotionReduced: Bool) throws {
        let panel = SwitcherTestGlassPanel(isMotionReduced: isMotionReduced)
        panel.show(state: buildState(listingWindows: false, cardGlass: nil), glassStore: panelGlass)
        let container = try #require(getGlass(of: panel).contentView)
        let highlight = try #require(container.subviews.first)
        let highlightLayer = try #require(highlight.layer)

        panel.update(state: buildState(listingWindows: false, cardGlass: nil, selectedIndex: 1))

        let isSliding = highlightLayer.animationKeys() != nil
        #expect(isSliding != isMotionReduced, "The highlight \(isSliding ? "slid" : "jumped")")
        panel.hide()
    }

    // MARK: pixel alignment

    @Test(arguments: [(scale: 1, expected: NSRect(x: 11, y: 4, width: 224, height: 141)), (scale: 2, expected: NSRect(x: 10.5, y: 3.5, width: 224, height: 141))])
    func edgesLandOnWholePixels(scale: CGFloat, expected: NSRect) {
        #expect(alignToPixels(NSRect(x: 10.5, y: 3.6, width: 224, height: 140.9), pixelScale: scale) == expected)
    }

    /// A window's card starts 3.5 points in, which only a 1x screen has no pixel for; the hint tray kept from the last opening moves along.
    @Test
    func contentIsAlignedToTheScreenItIsBuiltFor() throws {
        let content = SwitcherPanelContent(isMotionReduced: { false })
        var hintTrays: [NSView] = []

        for pixelScale in [1, 2] as [CGFloat] {
            content.rebuild(state: buildState(listingWindows: true, cardGlass: cardGlass), glassStore: panelGlass, pixelScale: pixelScale, showsHintsAtOnce: true)
            let container = try #require(content.glass?.contentView)
            let cell = try getElement(getCells(in: container), at: 0)
            #expect(cell.card.frame == alignToPixels(windowCardFrameInCell, pixelScale: pixelScale), "Card is not aligned at \(pixelScale)x")
            hintTrays.append(try #require(container.subviews.first { $0 is HintBandView }?.subviews.first))
        }

        #expect(hintTrays[0] !== hintTrays[1], "The hints kept the other screen's alignment")
    }

    // MARK: helpers

    /// Two cells, the first selected: apps test.app.0 and test.app.1, or windows 1 and 2.
    private func buildState(listingWindows: Bool, cardGlass: GlassStore?, selectedIndex: Int = 0, itemCount: Int = 2) -> SwitcherState {
        let items = listingWindows
            ? SwitcherItems.windows((0..<itemCount).map { workspace.buildWindow(windowID: CGWindowID($0 + 1)) }, of: workspace.buildApp(index: 0))
            : .apps((0..<itemCount).map { workspace.buildApp(index: $0) }, whitelistOnly: false, badges: [:])

        return SwitcherState(
            list: SwitcherList(items: items, cellsPerRow: itemCount, selectedIndex: selectedIndex),
            thumbnails: [:],
            cardGlass: cardGlass,
            isFilterEnabled: false,
            dimHiddenApps: true,
            whitelisted: []
        )
    }

    /// In one row unless cellsPerRow says otherwise.
    private func buildState(apps: [SwitcherFakeApp], dimHiddenApps: Bool, whitelisted: Set<String>, cellsPerRow: Int? = nil) -> SwitcherState {
        return SwitcherState(
            list: SwitcherList(items: .apps(apps, whitelistOnly: false, badges: [:]), cellsPerRow: cellsPerRow ?? apps.count),
            thumbnails: [:],
            cardGlass: nil,
            isFilterEnabled: false,
            dimHiddenApps: dimHiddenApps,
            whitelisted: whitelisted
        )
    }

    /// Every app whitelisted unless whitelisted says otherwise.
    private func buildState(apps: [SwitcherFakeApp], appBadges: [pid_t: String], cardGlass: GlassStore?, whitelistOnly: Bool,
                            whitelisted: Set<String>? = nil) -> SwitcherState {
        return SwitcherState(
            list: SwitcherList(items: .apps(apps, whitelistOnly: whitelistOnly, badges: appBadges), cellsPerRow: apps.count),
            thumbnails: [:],
            cardGlass: cardGlass,
            isFilterEnabled: whitelistOnly,
            dimHiddenApps: true,
            whitelisted: whitelisted ?? Set(apps.compactMap { $0.bundleIdentifier })
        )
    }

    private func getIconCell(in content: SwitcherPanelContent, at index: Int, sourceLocation: SourceLocation = #_sourceLocation) throws -> IconCellView {
        let container = try #require(content.glass?.contentView, "The content has no container", sourceLocation: sourceLocation)
        let cell = try getElement(getCells(in: container), at: index, sourceLocation: sourceLocation)
        return try #require(cell as? IconCellView, "Not an app cell", sourceLocation: sourceLocation)
    }

    private func getDockBadge(in cell: IconCellView, sourceLocation: SourceLocation = #_sourceLocation) throws -> DockBadgeView {
        let badges = cell.subviews.compactMap { $0 as? DockBadgeView }
        try #require(badges.count == 1, "The cell does not have one Dock badge", sourceLocation: sourceLocation)
        return badges[0]
    }

    private func getLabel(of badge: DockBadgeView, sourceLocation: SourceLocation = #_sourceLocation) throws -> NSTextField {
        return try #require(badge.subviews.first as? NSTextField, "The badge has no text", sourceLocation: sourceLocation)
    }

    private func getText(of badge: DockBadgeView, sourceLocation: SourceLocation = #_sourceLocation) throws -> String {
        return try getLabel(of: badge, sourceLocation: sourceLocation).stringValue
    }

    /// Of every label in the view, at any depth.
    private func getTexts(in view: NSView) -> [String] {
        if let label = view as? NSTextField { return [label.stringValue] }

        return view.subviews.flatMap { getTexts(in: $0) }
    }

    private func buildSettingsWindow() -> NSWindow {
        return NSWindow(contentRect: NSRect(x: 360, y: 180, width: 720, height: 540), styleMask: .titled, backing: .buffered, defer: false)
    }

    private func getGlass(of panel: NSWindow, sourceLocation: SourceLocation = #_sourceLocation) throws -> NSGlassEffectView {
        return try #require(panel.contentView as? NSGlassEffectView, "The panel does not show the glass", sourceLocation: sourceLocation)
    }

    /// The element at that index of views the content built.
    private func getElement<Element>(_ elements: [Element], at index: Int, sourceLocation: SourceLocation = #_sourceLocation) throws -> Element {
        try #require(index < elements.count, "The content built fewer views", sourceLocation: sourceLocation)
        return elements[index]
    }

    private func getCells(in container: NSView) -> [SwitcherCellView] {
        return container.subviews.compactMap { $0 as? SwitcherCellView }
    }

    private func expectSameViews(glass: NSGlassEffectView, container: NSView, cells: [SwitcherCellView],
                                 sourceLocation: SourceLocation = #_sourceLocation) {
        #expect(glass.contentView === container, "Appearance change rebuilt content", sourceLocation: sourceLocation)
        let currentCells = getCells(in: container)
        #expect(currentCells.count == cells.count, "Appearance change changed the cells", sourceLocation: sourceLocation)
        for (current, original) in zip(currentCells, cells) {
            #expect(current === original, "Appearance change replaced a cell", sourceLocation: sourceLocation)
        }
    }

    private func expectFrame(_ frame: NSRect, near expectedFrame: NSRect, _ comment: Comment, sourceLocation: SourceLocation = #_sourceLocation) {
        #expect(isFrame(frame, near: expectedFrame), comment, sourceLocation: sourceLocation)
    }

    /// Of the same size and within a pixel, as the window server places windows on whole pixels.
    private func isFrame(_ frame: NSRect, near expectedFrame: NSRect) -> Bool {
        let pixel = 1 / NSScreen.main!.backingScaleFactor

        if frame.size != expectedFrame.size { return false }
        if abs(frame.minX - expectedFrame.minX) > pixel { return false }
        return abs(frame.minY - expectedFrame.minY) <= pixel
    }

    /// The first cell's card and its parts, with a known image in the cell's image view.
    private func buildCardViews(listingWindows: Bool) throws -> SwitcherCardViews {
        let content = SwitcherPanelContent(isMotionReduced: { false })
        let state = buildState(listingWindows: listingWindows, cardGlass: cardGlass)
        content.rebuild(state: state, glassStore: panelGlass, pixelScale: 1, showsHintsAtOnce: false)
        let glass = try #require(content.glass)
        let container = try #require(glass.contentView)
        let cells = getCells(in: container)
        let cell = try getElement(cells, at: 0)
        let card = cell.card
        let imageView = try #require(getElement(cell.subviews, at: 1) as? NSImageView)
        let image = NSImage(size: NSSize(width: 32, height: 32))
        imageView.image = image

        #expect(card.frame == alignToPixels(listingWindows ? windowCardFrameInCell : iconCardFrameInCell, pixelScale: 1), "Card does not frame its content")
        let border = try getElement(card.subviews, at: 2)
        #expect(border.frame == card.bounds, "Card border did not resize with the card")

        let blur = try #require(getElement(card.subviews, at: 0) as? NSVisualEffectView)
        let tint = try getElement(card.subviews, at: 1)

        return SwitcherCardViews(
            content: content, state: state, glass: glass, container: container, cells: cells, cell: cell, card: card,
            blur: blur, tint: tint, border: border, imageView: imageView, image: image
        )
    }
}

struct SwitcherCardViews {
    let content: SwitcherPanelContent
    let state: SwitcherState
    let glass: NSGlassEffectView
    let container: NSView
    let cells: [SwitcherCellView]
    let cell: SwitcherCellView
    let card: SwitcherCardView
    let blur: NSVisualEffectView
    let tint: NSView
    let border: NSView
    let imageView: NSImageView
    let image: NSImage
}
