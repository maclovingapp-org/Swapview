import CoreGraphics
import Foundation

/// The contact sheet's fixed proportions. All in points.
public struct SheetMetrics: Sendable, Equatable {
    /// The widest a frame gets (few windows).
    public var maxFrameWidth: CGFloat = 288
    /// The narrowest a frame gets before the sheet scrolls instead.
    public var minFrameWidth: CGFloat = 136
    /// Picture height ÷ width (16:10, the shape of most Mac windows).
    public var pictureAspect: CGFloat = 0.625
    /// The caption strip under each picture: title and app.
    public var captionHeight: CGFloat = 40
    /// Space between frames. Leaves room for the selection frame (4 pt outside the picture, 3 pt thick).
    public var gap: CGFloat = 20
    /// Margins around the grid.
    public var horizontalPadding: CGFloat = 28
    public var verticalPadding: CGFloat = 12
    /// The edge strips above and below the grid (scope and filter; key hints).
    public var headerHeight: CGFloat = 44
    public var footerHeight: CGFloat = 38
    /// The narrowest panel, so the edge strips fit.
    public var minPanelWidth: CGFloat = 520
    /// The panel used for the empty and permission states.
    public var messagePanelSize = CGSize(width: 520, height: 236)

    public init() {}

    /// Metrics for a text size: the caption grows with the type.
    public static func forTextScale(_ scale: CGFloat) -> SheetMetrics {
        var metrics = SheetMetrics()
        metrics.captionHeight = (40 * scale).rounded()
        metrics.headerHeight = (44 * scale).rounded()
        metrics.footerHeight = (38 * scale).rounded()
        return metrics
    }
}

/// Where the frames go for a given number of windows and screen space.
public struct SheetLayout: Sendable, Equatable {
    public var count: Int
    public var columns: Int
    public var rows: Int
    /// One frame: picture plus caption.
    public var frameWidth: CGFloat
    public var pictureHeight: CGFloat
    public var captionHeight: CGFloat
    public var gap: CGFloat
    /// The whole grid (may be taller than the viewport).
    public var gridSize: CGSize
    /// The visible part of the grid.
    public var viewportSize: CGSize
    /// The panel, including padding and edge strips.
    public var panelSize: CGSize
    public var scrolls: Bool

    public var frameHeight: CGFloat { pictureHeight + captionHeight }

    /// Lays out `count` frames inside `available` (the largest panel the display allows).
    ///
    /// Frames start as large as `maxFrameWidth` and shrink until every row fits; rows are balanced so the last
    /// row is never much shorter than the others. Below `minFrameWidth` the sheet scrolls instead.
    public static func compute(count: Int, available: CGSize, metrics: SheetMetrics = SheetMetrics()) -> SheetLayout {
        let m = metrics
        guard count > 0 else {
            let size = CGSize(width: min(m.messagePanelSize.width, available.width), height: min(m.messagePanelSize.height, available.height))
            return SheetLayout(
                count: 0, columns: 0, rows: 0, frameWidth: 0, pictureHeight: 0, captionHeight: m.captionHeight, gap: m.gap,
                gridSize: .zero, viewportSize: .zero, panelSize: size, scrolls: false
            )
        }
        let innerWidth = max(m.minFrameWidth, available.width - 2 * m.horizontalPadding)
        let innerHeight = max(0, available.height - m.headerHeight - m.footerHeight - 2 * m.verticalPadding)

        func columnsFitting(_ width: CGFloat) -> Int {
            max(1, min(count, Int(((innerWidth + m.gap) / (width + m.gap)).rounded(.down))))
        }

        var width = m.maxFrameWidth
        while width >= m.minFrameWidth {
            let maxColumns = columnsFitting(width)
            let rows = Int((Double(count) / Double(maxColumns)).rounded(.up))
            let columns = Int((Double(count) / Double(rows)).rounded(.up))
            let frameHeight = (width * m.pictureAspect).rounded() + m.captionHeight
            let gridHeight = CGFloat(rows) * frameHeight + CGFloat(rows - 1) * m.gap
            if gridHeight <= innerHeight {
                return make(count: count, columns: columns, rows: rows, width: width, viewportHeight: gridHeight, metrics: m)
            }
            width -= 4
        }

        // Too many to fit at the smallest size: keep the smallest frames and scroll.
        let width0 = m.minFrameWidth
        let columns = columnsFitting(width0)
        let rows = Int((Double(count) / Double(columns)).rounded(.up))
        let frameHeight = (width0 * m.pictureAspect).rounded() + m.captionHeight
        let visibleRows = max(1, Int(((innerHeight + m.gap) / (frameHeight + m.gap)).rounded(.down)))
        // Show a slice of the next row so it's clear the sheet scrolls.
        let viewport = min(
            CGFloat(rows) * frameHeight + CGFloat(rows - 1) * m.gap,
            CGFloat(visibleRows) * (frameHeight + m.gap) + min(frameHeight * 0.35, max(0, innerHeight - CGFloat(visibleRows) * (frameHeight + m.gap)))
        )
        return make(count: count, columns: columns, rows: rows, width: width0, viewportHeight: viewport, metrics: m)
    }

    private static func make(count: Int, columns: Int, rows: Int, width: CGFloat, viewportHeight: CGFloat, metrics m: SheetMetrics) -> SheetLayout {
        let pictureHeight = (width * m.pictureAspect).rounded()
        let gridWidth = CGFloat(columns) * width + CGFloat(columns - 1) * m.gap
        let gridHeight = CGFloat(rows) * (pictureHeight + m.captionHeight) + CGFloat(rows - 1) * m.gap
        let panelWidth = max(m.minPanelWidth, gridWidth + 2 * m.horizontalPadding)
        let panelHeight = m.headerHeight + m.footerHeight + 2 * m.verticalPadding + viewportHeight
        return SheetLayout(
            count: count, columns: columns, rows: rows, frameWidth: width, pictureHeight: pictureHeight,
            captionHeight: m.captionHeight, gap: m.gap, gridSize: CGSize(width: gridWidth, height: gridHeight),
            viewportSize: CGSize(width: gridWidth, height: viewportHeight),
            panelSize: CGSize(width: panelWidth.rounded(), height: panelHeight.rounded()), scrolls: gridHeight > viewportHeight + 0.5
        )
    }

    /// The same frames and panel for fewer (filtered) windows: the panel keeps its size while you type.
    public func refitted(count: Int) -> SheetLayout {
        guard columns > 0 else { return self }
        var copy = self
        copy.count = count
        copy.rows = max(1, Int((Double(count) / Double(columns)).rounded(.up)))
        copy.gridSize.height = CGFloat(copy.rows) * frameHeight + CGFloat(copy.rows - 1) * gap
        copy.scrolls = copy.gridSize.height > viewportSize.height + 0.5
        return copy
    }

    /// The row and column of the frame at `index`.
    public func position(of index: Int) -> (row: Int, column: Int) {
        guard columns > 0 else { return (0, 0) }
        return (index / columns, index % columns)
    }

    /// The frame's rectangle inside the grid (top-left origin).
    public func rect(of index: Int) -> CGRect {
        let (row, column) = position(of: index)
        return CGRect(
            x: CGFloat(column) * (frameWidth + gap), y: CGFloat(row) * (frameHeight + gap),
            width: frameWidth, height: frameHeight
        )
    }
}
