import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// How a feed widget arranges its games.
public enum WidgetLayoutStyle: String, Sendable, CaseIterable, Codable {
    /// The package picks: currently a grid.
    case automatic
    /// Covers in rows and columns, title under each.
    case grid
    /// One game per row: small cover, title, date.
    case list
}

/// The numbers the layout is worked out from. All in points.
public struct WidgetLayoutMetrics: Sendable, Equatable {
    /// Space between the widget's edge and its content, on every side.
    public var padding: CGFloat = 12
    /// Gap between grid cells.
    public var spacing: CGFloat = 8
    /// Space inside a grid cell's card, around the cover and title. 0 draws no inset.
    public var cellPadding: CGFloat = 0
    /// A grid never makes a cell narrower than this.
    public var minimumCellWidth: CGFloat = 72
    /// A grid never makes a cover shorter than this.
    public var minimumCoverHeight: CGFloat = 64
    /// Width divided by height of typical box art. The grid picks the arrangement that draws
    /// art of this shape largest.
    public var preferredCoverAspect: CGFloat = 0.8
    /// The tallest cover shape allowed (width divided by height). Stops a cell stretching to a
    /// thin strip when there are few games in a tall widget.
    public var tallestCoverAspect: CGFloat = 0.6
    /// Gap between a cover and the title under it.
    public var textTopSpacing: CGFloat = 4
    /// Height of one title line in a grid cell (11 pt text).
    public var titleLineHeight: CGFloat = 14
    /// Height of the badge and date line in a grid cell (10 pt text).
    public var metaLineHeight: CGFloat = 14
    /// Height of the feed name above the games, and the gap under it.
    public var headerHeight: CGFloat = 16
    public var headerSpacing: CGFloat = 6
    /// The header is dropped when the widget is shorter than this.
    public var minimumHeightForHeader: CGFloat = 150
    /// Row heights a list tries, tallest first.
    public var listRowHeights: [CGFloat] = [44, 38, 32]
    /// Gap between list rows.
    public var listRowSpacing: CGFloat = 6
    /// A list uses two columns when each can be at least this wide.
    public var listMinimumColumnWidth: CGFloat = 260
    /// Gap between list columns.
    public var listColumnSpacing: CGFloat = 12
    /// A list row is never stretched taller than this.
    public var listMaximumRowHeight: CGFloat = 52

    public init() {}
}

/// A grid that fits inside its content rect. It fills the width; it is centred when shorter.
public struct WidgetGridPlan: Sendable, Equatable {
    public var columns: Int
    public var rows: Int
    /// Outer size of one cell, card inset included.
    public var cellSize: CGSize
    /// Size of the rect the cover is fitted into.
    public var coverSize: CGSize
    public var titleLines: Int
    public var showsMeta: Bool
    public var spacing: CGFloat

    public var capacity: Int { columns * rows }
}

/// A list of fixed-height rows that fits inside its content rect.
public struct WidgetListPlan: Sendable, Equatable {
    public var columns: Int
    public var rows: Int
    public var rowHeight: CGFloat
    public var columnWidth: CGFloat
    public var rowSpacing: CGFloat
    public var columnSpacing: CGFloat

    public var capacity: Int { columns * rows }
}

public enum WidgetLayoutPlan: Sendable, Equatable {
    /// One game filling the widget.
    case hero
    case grid(WidgetGridPlan)
    case list(WidgetListPlan)

    /// How many games the plan can show.
    public var capacity: Int {
        switch self {
        case .hero: return 1
        case .grid(let plan): return plan.capacity
        case .list(let plan): return plan.capacity
        }
    }

    /// The longest edge, in points, a cover is drawn at. Used to size decoded artwork.
    public func longestCoverEdge(in contentSize: CGSize) -> CGFloat {
        switch self {
        case .hero: return max(contentSize.width, contentSize.height)
        case .grid(let plan): return max(plan.coverSize.width, plan.coverSize.height)
        case .list(let plan): return plan.rowHeight
        }
    }
}

/// A whole widget's layout: whether the feed name shows, the rect left for games, and their plan.
public struct WidgetLayout: Sendable, Equatable {
    public var showsHeader: Bool
    /// The space the games are laid out in, after padding and header.
    public var contentSize: CGSize
    public var plan: WidgetLayoutPlan

    /// How many of `itemCount` games the layout shows.
    public func visibleCount(of itemCount: Int) -> Int { min(itemCount, plan.capacity) }
}

/// Works out a feed widget's layout from its real size. Pure: same inputs, same answer.
public enum WidgetLayoutEngine {

    /// - Parameters:
    ///   - widgetSize: the widget's full size, content margins disabled.
    ///   - prefersHero: true for the small family, which always shows one game.
    ///   - wantsHeader: whether the host wants the feed name above the games.
    public static func layout(
        widgetSize: CGSize,
        style: WidgetLayoutStyle,
        itemCount: Int,
        prefersHero: Bool,
        wantsHeader: Bool = true,
        metrics: WidgetLayoutMetrics = WidgetLayoutMetrics()
    ) -> WidgetLayout {
        let inner = CGSize(
            width: max(0, widgetSize.width - metrics.padding * 2),
            height: max(0, widgetSize.height - metrics.padding * 2)
        )
        if prefersHero || (itemCount <= 1 && style != .list) {
            return WidgetLayout(showsHeader: false, contentSize: inner, plan: .hero)
        }
        let showsHeader = wantsHeader && widgetSize.height >= metrics.minimumHeightForHeader
        let content = CGSize(
            width: inner.width,
            height: showsHeader ? max(0, inner.height - metrics.headerHeight - metrics.headerSpacing) : inner.height
        )
        let plan = plan(contentSize: content, style: style, itemCount: itemCount, metrics: metrics)
        if case .hero = plan {
            return WidgetLayout(showsHeader: false, contentSize: inner, plan: .hero)
        }
        return WidgetLayout(showsHeader: showsHeader, contentSize: content, plan: plan)
    }

    /// The plan for a known content rect. Falls back to `.hero` when not even one cell or row fits.
    public static func plan(
        contentSize: CGSize,
        style: WidgetLayoutStyle,
        itemCount: Int,
        metrics: WidgetLayoutMetrics = WidgetLayoutMetrics()
    ) -> WidgetLayoutPlan {
        let count = max(1, itemCount)
        switch style {
        case .list:
            return listPlan(contentSize: contentSize, itemCount: count, metrics: metrics).map(WidgetLayoutPlan.list) ?? .hero
        case .automatic, .grid:
            return gridPlan(contentSize: contentSize, itemCount: count, metrics: metrics).map(WidgetLayoutPlan.grid) ?? .hero
        }
    }

    // MARK: Grid

    /// Title and meta combinations a cell may use, richest first.
    private static let textVariants: [(titleLines: Int, showsMeta: Bool)] = [(2, true), (1, true), (1, false)]

    static func gridPlan(contentSize: CGSize, itemCount: Int, metrics: WidgetLayoutMetrics) -> WidgetGridPlan? {
        let spacing = metrics.spacing
        let maxColumns = Int((contentSize.width + spacing) / (metrics.minimumCellWidth + spacing))
        let minimumCellHeight = metrics.minimumCoverHeight + textHeight(titleLines: 1, showsMeta: false, metrics: metrics) + metrics.cellPadding * 2
        let maxRows = Int((contentSize.height + spacing) / (minimumCellHeight + spacing))
        guard maxColumns >= 1, maxRows >= 1 else { return nil }

        var best: (plan: WidgetGridPlan, shown: Int, artArea: CGFloat, empty: Int)?
        for columns in 1...maxColumns {
            let cellWidth = (contentSize.width - CGFloat(columns - 1) * spacing) / CGFloat(columns)
            for rows in 1...maxRows {
                let cellHeight = (contentSize.height - CGFloat(rows - 1) * spacing) / CGFloat(rows)
                guard let candidate = gridCandidate(
                    columns: columns, rows: rows, cellSize: CGSize(width: cellWidth, height: cellHeight), metrics: metrics
                ) else { continue }
                let shown = min(itemCount, candidate.capacity)
                let artArea = fittedArea(aspect: metrics.preferredCoverAspect, in: candidate.coverSize)
                let empty = candidate.capacity - shown
                let better: Bool
                if let best {
                    if shown != best.shown {
                        better = shown > best.shown
                    } else if abs(artArea - best.artArea) > best.artArea * areaTieTolerance {
                        better = artArea > best.artArea
                    } else {
                        better = empty < best.empty
                    }
                } else {
                    better = true
                }
                if better { best = (candidate, shown, artArea, empty) }
            }
        }
        return best?.plan
    }

    private static func gridCandidate(columns: Int, rows: Int, cellSize: CGSize, metrics: WidgetLayoutMetrics) -> WidgetGridPlan? {
        let coverWidth = cellSize.width - metrics.cellPadding * 2
        for variant in textVariants {
            let text = textHeight(titleLines: variant.titleLines, showsMeta: variant.showsMeta, metrics: metrics)
            let available = cellSize.height - metrics.cellPadding * 2 - text
            if available >= metrics.minimumCoverHeight {
                let coverHeight = max(metrics.minimumCoverHeight, min(available, coverWidth / metrics.tallestCoverAspect))
                return WidgetGridPlan(
                    columns: columns,
                    rows: rows,
                    cellSize: CGSize(width: cellSize.width, height: coverHeight + text + metrics.cellPadding * 2),
                    coverSize: CGSize(width: coverWidth, height: coverHeight),
                    titleLines: variant.titleLines,
                    showsMeta: variant.showsMeta,
                    spacing: metrics.spacing
                )
            }
        }
        return nil
    }

    /// Two arrangements whose art areas differ by less than this share count as equal.
    private static let areaTieTolerance: CGFloat = 0.02

    /// Area of a picture of the given shape fitted inside `box`.
    private static func fittedArea(aspect: CGFloat, in box: CGSize) -> CGFloat {
        let width = min(box.width, box.height * aspect)
        return width * (width / aspect)
    }

    /// Height reserved under a cover for the title and the optional meta line.
    public static func textHeight(titleLines: Int, showsMeta: Bool, metrics: WidgetLayoutMetrics) -> CGFloat {
        metrics.textTopSpacing + CGFloat(titleLines) * metrics.titleLineHeight + (showsMeta ? metrics.metaLineHeight : 0)
    }

    // MARK: List

    static func listPlan(contentSize: CGSize, itemCount: Int, metrics: WidgetLayoutMetrics) -> WidgetListPlan? {
        let twoColumnWidth = metrics.listMinimumColumnWidth * 2 + metrics.listColumnSpacing
        let columns = contentSize.width >= twoColumnWidth ? 2 : 1
        let columnWidth = (contentSize.width - CGFloat(columns - 1) * metrics.listColumnSpacing) / CGFloat(columns)
        let spacing = metrics.listRowSpacing
        let heights = metrics.listRowHeights.sorted(by: >)
        guard let shortest = heights.last else { return nil }

        func rowsThatFit(_ height: CGFloat) -> Int {
            Int((contentSize.height + spacing) / (height + spacing))
        }
        // The tallest row height that still shows every game; otherwise the most rows there is room for.
        let neededRows = Int((Double(itemCount) / Double(columns)).rounded(.up))
        let chosenHeight = heights.first(where: { rowsThatFit($0) >= neededRows }) ?? shortest
        let rows = min(rowsThatFit(chosenHeight), neededRows)
        guard rows >= 1 else { return nil }
        // Share spare height between the rows, up to a limit, so a short list does not look lost.
        let stretched = (contentSize.height - CGFloat(rows - 1) * spacing) / CGFloat(rows)
        let rowHeight = min(max(chosenHeight, stretched), max(chosenHeight, metrics.listMaximumRowHeight))
        return WidgetListPlan(
            columns: columns,
            rows: rows,
            rowHeight: rowHeight,
            columnWidth: columnWidth,
            rowSpacing: spacing,
            columnSpacing: metrics.listColumnSpacing
        )
    }
}
