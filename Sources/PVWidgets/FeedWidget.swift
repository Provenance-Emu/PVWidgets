#if canImport(WidgetKit) && canImport(AppIntents) && !os(tvOS) && !os(watchOS)
import AppIntents
import SwiftUI
import WidgetKit

public struct FeedWidgetEntry: TimelineEntry {
    public let date: Date
    public let feed: WidgetFeed
    public let items: [LoadedWidgetItem]
    public let style: WidgetLayoutStyle
}

/// Describes one feed widget an app offers. The app keeps its own `Widget` type (so its
/// `kind` stays stable) and returns `configuration` from `body`.
public struct FeedWidgetDefinition {
    public var kind: String
    public var displayName: LocalizedStringResource
    public var description: LocalizedStringResource
    /// Shown until the person picks another feed on the edit screen.
    public var defaultFeed: WidgetFeed
    /// What "Automatic" means for this widget.
    public var defaultStyle: WidgetLayoutStyle
    public var families: [WidgetFamily]
    /// Opened when the widget is tapped outside any game. `nil` opens the app.
    public var fallbackURL: URL?
    /// Minutes until the system is asked to redraw. The app should also reload timelines when its data changes.
    public var refreshMinutes: Int

    public init(
        kind: String,
        displayName: LocalizedStringResource,
        description: LocalizedStringResource,
        defaultFeed: WidgetFeed,
        defaultStyle: WidgetLayoutStyle = .grid,
        families: [WidgetFamily] = [.systemSmall, .systemMedium, .systemLarge, .systemExtraLarge],
        fallbackURL: URL? = nil,
        refreshMinutes: Int = 30
    ) {
        self.kind = kind
        self.displayName = displayName
        self.description = description
        self.defaultFeed = defaultFeed
        self.defaultStyle = defaultStyle
        self.families = families
        self.fallbackURL = fallbackURL
        self.refreshMinutes = refreshMinutes
    }

    public var configuration: some WidgetConfiguration {
        let fallbackURL = fallbackURL
        return AppIntentConfiguration(
            kind: kind,
            intent: FeedWidgetIntent.self,
            provider: FeedWidgetProvider(defaultFeed: defaultFeed, defaultStyle: defaultStyle, refreshMinutes: refreshMinutes)
        ) { entry in
            FeedWidgetEntryView(entry: entry)
                .containerBackground(for: .widget) { PVWidgetsHost.theme.background }
                .widgetURL(entry.items.first?.item.launchURL ?? fallbackURL)
        }
        .configurationDisplayName(displayName)
        .description(description)
        .supportedFamilies(families)
        // The package applies its own padding, so the provider can work out the layout
        // (and how many covers to decode) from the widget's size alone.
        .contentMarginsDisabled()
    }
}

struct FeedWidgetEntryView: View {
    let entry: FeedWidgetEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        FeedWidgetView(
            feed: entry.feed,
            items: entry.items,
            style: entry.style,
            prefersHero: family == .systemSmall,
            now: entry.date
        )
    }
}

public struct FeedWidgetProvider: AppIntentTimelineProvider {
    let defaultFeed: WidgetFeed
    let defaultStyle: WidgetLayoutStyle
    let refreshMinutes: Int

    /// More than any widget size can show; the layout decides how many are kept.
    static let fetchLimit = 32

    public func placeholder(in context: Context) -> FeedWidgetEntry {
        FeedWidgetEntry(date: Date(), feed: defaultFeed, items: [], style: defaultStyle)
    }

    public func snapshot(for configuration: FeedWidgetIntent, in context: Context) async -> FeedWidgetEntry {
        entry(for: configuration, in: context)
    }

    public func timeline(for configuration: FeedWidgetIntent, in context: Context) async -> Timeline<FeedWidgetEntry> {
        let entry = entry(for: configuration, in: context)
        let next = Calendar.current.date(byAdding: .minute, value: refreshMinutes, to: entry.date) ?? entry.date
        return Timeline(entries: [entry], policy: .after(next))
    }

    private func entry(for configuration: FeedWidgetIntent, in context: Context) -> FeedWidgetEntry {
        let feed = configuration.feed.flatMap { PVWidgetsHost.feed(WidgetFeed.ID(rawValue: $0.id)) } ?? defaultFeed
        let chosen = configuration.layout.style
        let style = chosen == .automatic ? defaultStyle : chosen
        let all = PVWidgetsHost.dataSource?.items(for: feed.id, limit: Self.fetchLimit) ?? []
        let items = Self.loadVisible(
            all, widgetSize: context.displaySize, style: style, prefersHero: context.family == .systemSmall, theme: PVWidgetsHost.theme
        )
        return FeedWidgetEntry(date: Date(), feed: feed, items: items, style: style)
    }

    /// Keeps only the games the layout shows at this size and decodes their covers to the size drawn.
    static func loadVisible(
        _ items: [WidgetItem], widgetSize: CGSize, style: WidgetLayoutStyle, prefersHero: Bool, theme: WidgetTheme
    ) -> [LoadedWidgetItem] {
        guard !items.isEmpty else { return [] }
        let layout = WidgetLayoutEngine.layout(
            widgetSize: widgetSize,
            style: style,
            itemCount: items.count,
            prefersHero: prefersHero,
            wantsHeader: theme.showsHeader,
            metrics: theme.metrics
        )
        let visible = Array(items.prefix(layout.plan.capacity))
        let budget = WidgetArtworkLoader.pixelBudget(
            longestEdge: layout.plan.longestCoverEdge(in: layout.contentSize), count: visible.count
        )
        return WidgetArtworkLoader.load(visible, maxPixelSize: budget)
    }
}
#endif
