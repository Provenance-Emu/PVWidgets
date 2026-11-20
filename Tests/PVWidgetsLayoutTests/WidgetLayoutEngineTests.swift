import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Testing
@testable import PVWidgetsLayout

/// Widget sizes Apple documents for iPhone and iPad, in points.
enum WidgetSizes {
    static let all: [(name: String, size: CGSize, small: Bool)] = [
        ("iPhone SE small", CGSize(width: 141, height: 141), true),
        ("iPhone SE medium", CGSize(width: 292, height: 141), false),
        ("iPhone SE large", CGSize(width: 292, height: 311), false),
        ("iPhone 17 small", CGSize(width: 158, height: 158), true),
        ("iPhone 17 medium", CGSize(width: 338, height: 158), false),
        ("iPhone 17 large", CGSize(width: 338, height: 354), false),
        ("iPhone Pro Max small", CGSize(width: 170, height: 170), true),
        ("iPhone Pro Max medium", CGSize(width: 364, height: 170), false),
        ("iPhone Pro Max large", CGSize(width: 364, height: 382), false),
        ("iPad mini small", CGSize(width: 141, height: 141), true),
        ("iPad mini medium", CGSize(width: 305.5, height: 141), false),
        ("iPad mini large", CGSize(width: 305.5, height: 305.5), false),
        ("iPad mini extra large", CGSize(width: 634.5, height: 305.5), false),
        ("iPad 11 small", CGSize(width: 155, height: 155), true),
        ("iPad 11 medium", CGSize(width: 342, height: 155), false),
        ("iPad 11 large", CGSize(width: 342, height: 342), false),
        ("iPad 11 extra large", CGSize(width: 715.5, height: 342), false),
        ("iPad 13 small", CGSize(width: 170, height: 170), true),
        ("iPad 13 medium", CGSize(width: 378.5, height: 170), false),
        ("iPad 13 large", CGSize(width: 378.5, height: 378.5), false),
        ("iPad 13 extra large", CGSize(width: 795, height: 378.5), false)
    ]
}

@Suite struct WidgetLayoutEngineTests {
    let metrics = WidgetLayoutMetrics()
    let tolerance: CGFloat = 0.01

    @Test func nothingEverLeavesTheContentRect() {
        for device in WidgetSizes.all {
            for style in WidgetLayoutStyle.allCases {
                for count in 0...24 {
                    let layout = WidgetLayoutEngine.layout(
                        widgetSize: device.size, style: style, itemCount: count, prefersHero: device.small, metrics: metrics
                    )
                    let label = "\(device.name) \(style) \(count)"
                    #expect(layout.plan.capacity >= 1, "\(label)")
                    switch layout.plan {
                    case .hero:
                        #expect(!layout.showsHeader, "\(label)")
                    case .grid(let grid):
                        let width = CGFloat(grid.columns) * grid.cellSize.width + CGFloat(grid.columns - 1) * grid.spacing
                        let height = CGFloat(grid.rows) * grid.cellSize.height + CGFloat(grid.rows - 1) * grid.spacing
                        #expect(width <= layout.contentSize.width + tolerance, "\(label)")
                        #expect(height <= layout.contentSize.height + tolerance, "\(label)")
                        #expect(grid.cellSize.width >= metrics.minimumCellWidth - tolerance, "\(label)")
                        #expect(grid.coverSize.height >= metrics.minimumCoverHeight - tolerance, "\(label)")
                        let text = WidgetLayoutEngine.textHeight(titleLines: grid.titleLines, showsMeta: grid.showsMeta, metrics: metrics)
                        #expect(grid.coverSize.height + text <= grid.cellSize.height + tolerance, "\(label)")
                    case .list(let list):
                        let width = CGFloat(list.columns) * list.columnWidth + CGFloat(list.columns - 1) * list.columnSpacing
                        let height = CGFloat(list.rows) * list.rowHeight + CGFloat(list.rows - 1) * list.rowSpacing
                        #expect(width <= layout.contentSize.width + tolerance, "\(label)")
                        #expect(height <= layout.contentSize.height + tolerance, "\(label)")
                        #expect(list.rowHeight >= (metrics.listRowHeights.min() ?? 0) - tolerance, "\(label)")
                    }
                    let headerAndPadding = metrics.padding * 2 + (layout.showsHeader ? metrics.headerHeight + metrics.headerSpacing : 0)
                    #expect(layout.contentSize.height + headerAndPadding <= device.size.height + tolerance, "\(label)")
                }
            }
        }
    }

    @Test func smallFamilyIsAlwaysOneGame() {
        for device in WidgetSizes.all where device.small {
            for style in WidgetLayoutStyle.allCases {
                let layout = WidgetLayoutEngine.layout(widgetSize: device.size, style: style, itemCount: 9, prefersHero: true)
                #expect(layout.plan == .hero)
            }
        }
    }

    @Test func oneGameFillsTheWidgetUnlessAListWasAsked() {
        let size = CGSize(width: 364, height: 382)
        #expect(WidgetLayoutEngine.layout(widgetSize: size, style: .grid, itemCount: 1, prefersHero: false).plan == .hero)
        guard case .list(let list) = WidgetLayoutEngine.layout(widgetSize: size, style: .list, itemCount: 1, prefersHero: false).plan else {
            Issue.record("a list was asked for")
            return
        }
        #expect(list.rows == 1)
    }

    @Test func mediumGridIsOneRow() {
        for device in WidgetSizes.all where device.name.hasSuffix("medium") {
            guard case .grid(let grid) = WidgetLayoutEngine.layout(
                widgetSize: device.size, style: .grid, itemCount: 12, prefersHero: false
            ).plan else {
                Issue.record("\(device.name) should be a grid")
                continue
            }
            #expect(grid.rows == 1, "\(device.name)")
            #expect(grid.columns >= 3, "\(device.name)")
        }
    }

    @Test func gridShowsEveryGameWhenThereIsRoom() {
        let size = CGSize(width: 342, height: 342)
        for count in 2...6 {
            let layout = WidgetLayoutEngine.layout(widgetSize: size, style: .grid, itemCount: count, prefersHero: false)
            #expect(layout.visibleCount(of: count) == count, "count \(count)")
        }
    }

    @Test func fewGamesGetBigCoversNotAStrip() {
        // Four games in a large widget should be two by two, not four thin columns.
        let layout = WidgetLayoutEngine.layout(
            widgetSize: CGSize(width: 364, height: 382), style: .grid, itemCount: 4, prefersHero: false
        )
        guard case .grid(let grid) = layout.plan else {
            Issue.record("expected a grid")
            return
        }
        #expect(grid.columns == 2)
        #expect(grid.rows == 2)
    }

    @Test func listUsesTwoColumnsOnlyWhenExtraLarge() {
        for device in WidgetSizes.all where !device.small {
            guard case .list(let list) = WidgetLayoutEngine.layout(
                widgetSize: device.size, style: .list, itemCount: 12, prefersHero: false
            ).plan else {
                Issue.record("\(device.name) should be a list")
                continue
            }
            #expect(list.columns == (device.name.hasSuffix("extra large") ? 2 : 1), "\(device.name)")
        }
    }

    @Test func listPrefersComfortableRowsWhenFewGames() {
        let layout = WidgetLayoutEngine.layout(
            widgetSize: CGSize(width: 364, height: 382), style: .list, itemCount: 3, prefersHero: false
        )
        guard case .list(let list) = layout.plan else {
            Issue.record("expected a list")
            return
        }
        #expect(list.rows == 3)
        #expect(list.rowHeight >= 44)
        #expect(list.rowHeight <= WidgetLayoutMetrics().listMaximumRowHeight)
    }

    @Test func headerIsDroppedWhenShort() {
        let short = WidgetLayoutEngine.layout(widgetSize: CGSize(width: 292, height: 141), style: .grid, itemCount: 4, prefersHero: false)
        #expect(!short.showsHeader)
        let tall = WidgetLayoutEngine.layout(widgetSize: CGSize(width: 364, height: 382), style: .grid, itemCount: 4, prefersHero: false)
        #expect(tall.showsHeader)
        let unwanted = WidgetLayoutEngine.layout(
            widgetSize: CGSize(width: 364, height: 382), style: .grid, itemCount: 4, prefersHero: false, wantsHeader: false
        )
        #expect(!unwanted.showsHeader)
    }

    @Test func cardInsetIsTakenOutOfTheCover() {
        var padded = WidgetLayoutMetrics()
        padded.cellPadding = 6
        guard case .grid(let grid) = WidgetLayoutEngine.plan(
            contentSize: CGSize(width: 340, height: 146), style: .grid, itemCount: 3, metrics: padded
        ) else {
            Issue.record("expected a grid")
            return
        }
        #expect(abs(grid.coverSize.width - (grid.cellSize.width - 12)) < 0.01)
        let text = WidgetLayoutEngine.textHeight(titleLines: grid.titleLines, showsMeta: grid.showsMeta, metrics: padded)
        #expect(grid.coverSize.height + text + 12 <= grid.cellSize.height + 0.01)
    }

    @Test func aRectTooSmallForAnythingFallsBackToOneGame() {
        #expect(WidgetLayoutEngine.plan(contentSize: CGSize(width: 40, height: 20), style: .grid, itemCount: 5) == .hero)
        #expect(WidgetLayoutEngine.plan(contentSize: CGSize(width: 40, height: 20), style: .list, itemCount: 5) == .hero)
    }
}
