import AppKit

/// Where the cells sit for a cell count, in the content counted from the top down: full rows from the top, centered on each other, the last one
/// possibly shorter; below them the hint band while it is shown.
struct SwitcherLayout {
    let contentSize: NSSize
    /// [index] -> the cell's frame in the content
    let cellFrames: [NSRect]
    /// Right below the rows' padding, where the panel grows to while the band is shown; outside the panel until then.
    let hintBandFrame: NSRect

    private let highlightFrameInCell: NSRect
    private let pixelScale: CGFloat

    init(cellCount: Int, cellsPerRow: Int, metrics: SwitcherCellMetrics, showsHintBand: Bool, pixelScale: CGFloat) {
        let cellSize = metrics.cellSize
        let rowCount = (cellCount + cellsPerRow - 1) / cellsPerRow
        let widestRowCellCount = min(cellCount, cellsPerRow)
        let width = CGFloat(widestRowCellCount) * cellSize.width + CGFloat(widestRowCellCount - 1) * itemSpacing + 2 * horizontalPadding
        let rowsHeight = CGFloat(rowCount) * cellSize.height + CGFloat(rowCount - 1) * metrics.rowSpacing + 2 * metrics.verticalPadding

        var frames: [NSRect] = []
        for index in 0..<cellCount {
            let row = index / cellsPerRow
            let x = horizontalPadding + getVisualColumn(index: index, cellCount: cellCount, cellsPerRow: cellsPerRow) * (cellSize.width + itemSpacing)
            let y = metrics.verticalPadding + CGFloat(row) * (cellSize.height + metrics.rowSpacing)

            frames.append(alignToPixels(NSRect(x: x, y: y, width: cellSize.width, height: cellSize.height), pixelScale: pixelScale))
        }

        contentSize = NSSize(width: width, height: showsHintBand ? rowsHeight + metrics.hintBandHeight : rowsHeight)
        cellFrames = frames
        hintBandFrame = NSRect(x: 0, y: rowsHeight, width: width, height: metrics.hintBandHeight)
        highlightFrameInCell = metrics.highlightFrameInCell
        self.pixelScale = pixelScale
    }

    /// Of an icon cell.
    func getIconFrame(index: Int) -> NSRect {
        return convertFromCell(iconFrameInCell, index: index)
    }

    /// Hugs the selected icon's squircle rather than boxing the whole cell, the name sitting below it, outside; around a window's thumbnail and
    /// title together.
    func getHighlightFrame(index: Int) -> NSRect {
        return alignToPixels(convertFromCell(highlightFrameInCell, index: index), pixelScale: pixelScale)
    }

    /// From a cell's own coordinates, which count up from its bottom edge.
    private func convertFromCell(_ rect: NSRect, index: Int) -> NSRect {
        let cellFrame = cellFrames[index]

        return NSRect(x: cellFrame.minX + rect.minX, y: cellFrame.maxY - rect.maxY, width: rect.width, height: rect.height)
    }
}

/// The column the cell is drawn in, fractional: rows are centered on the widest, so a shorter one is shifted right by half a column per missing cell.
func getVisualColumn(index: Int, cellCount: Int, cellsPerRow: Int) -> CGFloat {
    let row = index / cellsPerRow
    let widestRowCellCount = min(cellCount, cellsPerRow)
    let rowCellCount = min(cellCount - row * cellsPerRow, cellsPerRow)

    return CGFloat(index % cellsPerRow) + CGFloat(widestRowCellCount - rowCellCount) / 2
}

/// Each edge on the nearest whole pixel of a screen with pixelScale pixels to the point: on a 1x screen the half-point constants would otherwise
/// blur. E.g. x 10.5, width 224: at 1x -> x 11, width 224; at 2x -> unchanged. Takes the scale, not the screen: with several displays
/// NSScreen.main asks the window server each time, too slow to look up for every rect.
func alignToPixels(_ rect: NSRect, pixelScale: CGFloat) -> NSRect {
    let toPixels = CGAffineTransform(scaleX: pixelScale, y: pixelScale)

    return NSIntegralRectWithOptions(rect.applying(toPixels), .alignAllEdgesNearest).applying(toPixels.inverted())
}
