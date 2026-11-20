import SwiftUI

/// Draws one feed at whatever size it is given. The arrangement comes from `WidgetLayoutEngine`,
/// worked out from the real size, so nothing is clipped at any widget size.
///
/// Has no WidgetKit dependency, so an app can also show it in a settings preview.
public struct FeedWidgetView: View {
    let feed: WidgetFeed
    let items: [LoadedWidgetItem]
    let style: WidgetLayoutStyle
    let prefersHero: Bool
    let theme: WidgetTheme
    let now: Date

    /// - Parameters:
    ///   - prefersHero: true for the small widget family, which shows one game.
    ///   - now: the moment relative dates ("2 hr ago") are measured from.
    public init(
        feed: WidgetFeed,
        items: [LoadedWidgetItem],
        style: WidgetLayoutStyle,
        prefersHero: Bool,
        theme: WidgetTheme = PVWidgetsHost.theme,
        now: Date = Date()
    ) {
        self.feed = feed
        self.items = items
        self.style = style
        self.prefersHero = prefersHero
        self.theme = theme
        self.now = now
    }

    public var body: some View {
        GeometryReader { proxy in
            content(for: proxy.size)
                .frame(width: proxy.size.width, height: proxy.size.height)
        }
    }

    @ViewBuilder
    private func content(for size: CGSize) -> some View {
        if items.isEmpty {
            WidgetEmptyState(feed: feed, theme: theme, compact: prefersHero)
                .padding(theme.metrics.padding)
        } else {
            let layout = WidgetLayoutEngine.layout(
                widgetSize: size,
                style: style,
                itemCount: items.count,
                prefersHero: prefersHero,
                wantsHeader: theme.showsHeader,
                metrics: theme.metrics
            )
            let visible = Array(items.prefix(layout.plan.capacity))
            VStack(alignment: .leading, spacing: theme.metrics.headerSpacing) {
                if layout.showsHeader {
                    WidgetFeedHeader(feed: feed, theme: theme)
                        .frame(height: theme.metrics.headerHeight)
                }
                Group {
                    switch layout.plan {
                    case .hero:
                        if let first = visible.first {
                            WidgetHeroTile(item: first, theme: theme, now: now)
                        }
                    case .grid(let plan):
                        WidgetGrid(items: visible, plan: plan, theme: theme, now: now)
                    case .list(let plan):
                        WidgetList(items: visible, plan: plan, theme: theme, now: now)
                    }
                }
                .frame(width: layout.contentSize.width, height: layout.contentSize.height)
            }
            .padding(theme.metrics.padding)
        }
    }
}

// MARK: - Pieces

struct WidgetFeedHeader: View {
    let feed: WidgetFeed
    let theme: WidgetTheme

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: feed.symbolName)
                .font(.system(size: 10, weight: .bold))
            Text(feed.title.uppercased())
                .font(.system(size: 10, weight: .bold, design: theme.fontDesign))
                .kerning(0.6)
                .lineLimit(1)
            Spacer(minLength: 0)
        }
        .foregroundStyle(theme.headerStyle)
        .accessibilityAddTraits(.isHeader)
    }
}

struct WidgetEmptyState: View {
    let feed: WidgetFeed
    let theme: WidgetTheme
    let compact: Bool

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: feed.symbolName)
                .font(.system(size: compact ? 22 : 28, weight: .semibold))
                .foregroundStyle(theme.headerStyle)
            Text(feed.emptyMessage)
                .font(.system(size: 12, weight: .medium, design: theme.fontDesign))
                .foregroundStyle(theme.metaStyle)
                .multilineTextAlignment(.center)
                .lineLimit(3)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// A cover, or a placeholder when the game has none.
struct WidgetCover: View {
    enum Scaling { case fit, fill }

    let artwork: CGImage?
    let theme: WidgetTheme
    let scaling: Scaling

    var body: some View {
        if let artwork {
            switch scaling {
            case .fit:
                // The corner radius follows the picture, not the box it is fitted in.
                Image(decorative: artwork, scale: 1)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: theme.coverCornerRadius, style: .continuous))
            case .fill:
                Color.clear
                    .overlay {
                        Image(decorative: artwork, scale: 1)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                    }
                    .clipped()
            }
        } else {
            RoundedRectangle(cornerRadius: scaling == .fit ? theme.coverCornerRadius : 0, style: .continuous)
                .fill(theme.coverPlaceholderFill)
                .overlay {
                    Image(systemName: "gamecontroller.fill")
                        .font(.system(size: 18))
                        .foregroundStyle(theme.metaStyle)
                }
        }
    }
}

struct WidgetBadge: View {
    let text: String
    let theme: WidgetTheme

    var body: some View {
        Text(text)
            .font(.system(size: 9, weight: .bold, design: theme.fontDesign))
            .foregroundStyle(theme.badgeTextStyle)
            .lineLimit(1)
            .padding(.horizontal, 5)
            .frame(height: 13)
            .background(Capsule().fill(theme.badgeFill))
    }
}

/// Badge and date on one line, dropping the date first when the cell is narrow.
struct WidgetMetaLine: View {
    let item: WidgetItem
    let theme: WidgetTheme
    let now: Date

    static func relativeText(for date: Date, now: Date) -> String {
        // Under a minute, or in the future (clock skew between devices), reads as "now".
        guard now.timeIntervalSince(date) >= 60 else {
            return String(localized: "now", comment: "Relative date for a game played under a minute ago")
        }
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: date, relativeTo: now)
    }

    private var badge: String? {
        guard let badge = item.badge?.trimmingCharacters(in: .whitespacesAndNewlines), !badge.isEmpty else { return nil }
        return badge
    }

    private var trailingText: String? {
        if let date = item.date { return Self.relativeText(for: date, now: now) }
        return item.subtitle
    }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            line(showsBadge: true, showsText: true)
            line(showsBadge: true, showsText: false)
            line(showsBadge: false, showsText: true)
        }
        .accessibilityElement(children: .combine)
    }

    private func line(showsBadge: Bool, showsText: Bool) -> some View {
        HStack(spacing: 4) {
            if showsBadge, let badge {
                WidgetBadge(text: badge, theme: theme)
            }
            if showsText || badge == nil, let trailingText {
                Text(trailingText)
                    .font(.system(size: 10, weight: .medium, design: theme.fontDesign))
                    .foregroundStyle(theme.metaStyle)
                    .lineLimit(1)
                    .fixedSize()
            }
        }
    }
}

/// Wraps a game in its launch link, or dims it when it cannot be launched.
struct WidgetLaunchLink<Content: View>: View {
    let item: WidgetItem
    @ViewBuilder let content: Content
    @Environment(\.widgetLinksDisabled) private var linksDisabled

    var body: some View {
        if linksDisabled {
            content
        } else if let url = item.launchURL {
            Link(destination: url) { content }
                .accessibilityLabel(item.title)
        } else {
            content.opacity(0.45)
        }
    }
}

// MARK: - Hero

struct WidgetHeroTile: View {
    let item: LoadedWidgetItem
    let theme: WidgetTheme
    let now: Date

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: theme.cellCornerRadius, style: .continuous)
    }

    var body: some View {
        WidgetLaunchLink(item: item.item) {
            ZStack(alignment: .bottomLeading) {
                WidgetCover(artwork: item.artwork, theme: theme, scaling: .fill)
                LinearGradient(colors: [.black.opacity(0), .black.opacity(0.85)], startPoint: .center, endPoint: .bottom)
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.item.title)
                        .font(.system(size: 14, weight: .bold, design: theme.fontDesign))
                        .foregroundStyle(.white)
                        .lineLimit(2)
                        .minimumScaleFactor(0.85)
                    WidgetMetaLine(item: item.item, theme: heroTheme, now: now)
                }
                .padding(10)
            }
            .clipShape(shape)
            .overlay {
                if let stroke = theme.heroStroke {
                    shape.strokeBorder(stroke, lineWidth: 1)
                }
            }
        }
    }

    /// Text sits on the darkened cover, so it is always light whatever the app's theme.
    private var heroTheme: WidgetTheme {
        var copy = theme
        copy.metaStyle = AnyShapeStyle(Color.white.opacity(0.8))
        return copy
    }
}

// MARK: - Grid

struct WidgetGrid: View {
    let items: [LoadedWidgetItem]
    let plan: WidgetGridPlan
    let theme: WidgetTheme
    let now: Date

    var body: some View {
        VStack(alignment: .leading, spacing: plan.spacing) {
            ForEach(0..<usedRows, id: \.self) { row in
                HStack(alignment: .top, spacing: plan.spacing) {
                    ForEach(items(inRow: row)) { item in
                        WidgetGridCell(item: item, plan: plan, theme: theme, now: now)
                    }
                }
            }
        }
        // Rows keep their left edge; the block as a whole is centred in the space it was given.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private var usedRows: Int {
        min(plan.rows, Int((Double(items.count) / Double(plan.columns)).rounded(.up)))
    }

    private func items(inRow row: Int) -> [LoadedWidgetItem] {
        let start = row * plan.columns
        return Array(items[start..<min(items.count, start + plan.columns)])
    }
}

struct WidgetGridCell: View {
    let item: LoadedWidgetItem
    let plan: WidgetGridPlan
    let theme: WidgetTheme
    let now: Date

    private var metrics: WidgetLayoutMetrics { theme.metrics }
    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: theme.cellCornerRadius, style: .continuous)
    }

    var body: some View {
        WidgetLaunchLink(item: item.item) {
            VStack(alignment: .leading, spacing: 0) {
                WidgetCover(artwork: item.artwork, theme: theme, scaling: .fit)
                    .frame(width: plan.coverSize.width, height: plan.coverSize.height)
                Text(item.item.title)
                    .font(.system(size: 11, weight: .semibold, design: theme.fontDesign))
                    .foregroundStyle(theme.titleStyle)
                    .lineLimit(plan.titleLines)
                    // Shrinks a little before a long word is broken across lines.
                    .minimumScaleFactor(0.8)
                    .multilineTextAlignment(.leading)
                    .frame(
                        width: plan.coverSize.width,
                        height: CGFloat(plan.titleLines) * metrics.titleLineHeight,
                        alignment: .topLeading
                    )
                    .padding(.top, metrics.textTopSpacing)
                if plan.showsMeta {
                    WidgetMetaLine(item: item.item, theme: theme, now: now)
                        .frame(width: plan.coverSize.width, height: metrics.metaLineHeight, alignment: .leading)
                        .clipped()
                }
            }
            .padding(metrics.cellPadding)
            .frame(width: plan.cellSize.width, height: plan.cellSize.height, alignment: .topLeading)
            .background {
                if let fill = theme.cellFill {
                    shape.fill(fill)
                }
            }
            .overlay {
                if let stroke = theme.cellStroke {
                    shape.strokeBorder(stroke, lineWidth: 1)
                }
            }
        }
    }
}

// MARK: - List

struct WidgetList: View {
    let items: [LoadedWidgetItem]
    let plan: WidgetListPlan
    let theme: WidgetTheme
    let now: Date

    var body: some View {
        HStack(alignment: .top, spacing: plan.columnSpacing) {
            ForEach(0..<plan.columns, id: \.self) { column in
                VStack(alignment: .leading, spacing: plan.rowSpacing) {
                    ForEach(items(inColumn: column)) { item in
                        WidgetListRow(item: item, plan: plan, theme: theme, now: now)
                    }
                }
                .frame(width: plan.columnWidth, alignment: .leading)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    /// Columns fill top to bottom, then left to right.
    private func items(inColumn column: Int) -> [LoadedWidgetItem] {
        let start = column * plan.rows
        guard start < items.count else { return [] }
        return Array(items[start..<min(items.count, start + plan.rows)])
    }
}

struct WidgetListRow: View {
    let item: LoadedWidgetItem
    let plan: WidgetListPlan
    let theme: WidgetTheme
    let now: Date

    private var badge: String? {
        guard let badge = item.item.badge?.trimmingCharacters(in: .whitespacesAndNewlines), !badge.isEmpty else { return nil }
        return badge
    }

    var body: some View {
        WidgetLaunchLink(item: item.item) {
            HStack(spacing: 8) {
                WidgetCover(artwork: item.artwork, theme: theme, scaling: .fit)
                    .frame(width: plan.rowHeight, height: plan.rowHeight)
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.item.title)
                        .font(.system(size: 13, weight: .semibold, design: theme.fontDesign))
                        .foregroundStyle(theme.titleStyle)
                        .lineLimit(1)
                    HStack(spacing: 4) {
                        if let badge {
                            WidgetBadge(text: badge, theme: theme)
                        }
                        if let subtitle = item.item.subtitle, !subtitle.isEmpty {
                            Text(subtitle)
                                .font(.system(size: 10, weight: .medium, design: theme.fontDesign))
                                .foregroundStyle(theme.metaStyle)
                                .lineLimit(1)
                        }
                    }
                }
                Spacer(minLength: 4)
                if let date = item.item.date {
                    Text(WidgetMetaLine.relativeText(for: date, now: now))
                        .font(.system(size: 10, weight: .medium, design: theme.fontDesign))
                        .foregroundStyle(theme.metaStyle)
                        .lineLimit(1)
                        .fixedSize()
                }
            }
            .frame(width: plan.columnWidth, height: plan.rowHeight, alignment: .leading)
        }
    }
}

// MARK: - Environment

private struct WidgetLinksDisabledKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// Draws games without their links. `ImageRenderer` cannot draw a `Link`, so picture
    /// tests and static previews set this.
    public var widgetLinksDisabled: Bool {
        get { self[WidgetLinksDisabledKey.self] }
        set { self[WidgetLinksDisabledKey.self] = newValue }
    }
}
