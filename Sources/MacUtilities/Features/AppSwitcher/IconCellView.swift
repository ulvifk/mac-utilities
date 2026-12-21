import AppKit
import CoreImage

/// An app icon with its card, whitelist marker and Dock badge.
final class IconCellView: SwitcherCellView {
    let icon = NSImageView()
    let dot = NSView()
    /// Nil for an app without a badge.
    private var dockBadge: DockBadgeView?

    convenience init(app: SwitcherApp, badgeText: String?, cardGlass: GlassStore?, pixelScale: CGFloat) {
        self.init(frame: .zero)

        card.frame = alignToPixels(iconCardFrameInCell, pixelScale: pixelScale)
        card.setCorners(radius: iconCardCornerRadius, curve: .continuous)

        icon.image = app.icon ?? NSImage()
        icon.image?.size = NSSize(width: iconSize, height: iconSize)
        icon.imageScaling = .scaleProportionallyUpOrDown
        icon.wantsLayer = true
        icon.frame = alignToPixels(iconFrameInCell, pixelScale: pixelScale)

        dot.wantsLayer = true
        dot.layer?.cornerRadius = dotSize / 2
        dot.layer?.backgroundColor = NSColor.systemGreen.cgColor
        dot.frame = alignToPixels(dotFrameInCell, pixelScale: pixelScale)

        addSubview(card)
        addSubview(icon)
        addSubview(dot)
        if let badgeText {
            let badge = buildDockBadge(text: badgeText, pixelScale: pixelScale)
            addSubview(badge)
            dockBadge = badge
        }

        card.updateGlass(cardGlass)
    }

    func showStatus(app: SwitcherApp, whitelisted: Bool, isFiltered: Bool, dimHiddenApps: Bool) {
        icon.alphaValue = 1
        if dimHiddenApps {
            icon.alphaValue = app.isHidden ? hiddenIconAlpha : 1
        }
        dockBadge?.alphaValue = icon.alphaValue

        if isFiltered {
            dot.isHidden = true
            icon.contentFilters = whitelisted ? [] : [buildGrayscaleFilter()]
            return
        }

        dot.isHidden = !whitelisted
        icon.contentFilters = []
    }

    /// Its top-right corner on the highlight's.
    private func buildDockBadge(text: String, pixelScale: CGFloat) -> DockBadgeView {
        let badge = DockBadgeView(text: text)
        let size = badge.frame.size

        badge.frame = alignToPixels(NSRect(
            x: iconCardFrameInCell.maxX - size.width, y: iconCardFrameInCell.maxY - size.height, width: size.width, height: size.height
        ), pixelScale: pixelScale)

        return badge
    }

    private func buildGrayscaleFilter() -> CIFilter {
        return CIFilter(name: "CIColorControls", parameters: [kCIInputSaturationKey: 0])!
    }
}
