#if canImport(WidgetKit) && canImport(AppIntents) && !os(tvOS) && !os(watchOS)
import AppIntents
import WidgetKit

/// The Layout choice on a feed widget's edit screen.
public enum WidgetLayoutOption: String, AppEnum {
    case automatic
    case grid
    case list

    public static let typeDisplayRepresentation: TypeDisplayRepresentation = "Layout"
    public static let caseDisplayRepresentations: [WidgetLayoutOption: DisplayRepresentation] = [
        .automatic: "Automatic",
        .grid: "Grid",
        .list: "List"
    ]

    public var style: WidgetLayoutStyle {
        switch self {
        case .automatic: return .automatic
        case .grid: return .grid
        case .list: return .list
        }
    }
}

/// A feed as the edit screen lists it. The choices are whatever the app's data source supplies.
public struct WidgetFeedEntity: AppEntity {
    public static let typeDisplayRepresentation: TypeDisplayRepresentation = "Game List"
    public static let defaultQuery = WidgetFeedQuery()

    public let id: String
    let title: String
    let symbolName: String

    public var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(title)", image: .init(systemName: symbolName))
    }

    init(_ feed: WidgetFeed) {
        id = feed.id.rawValue
        title = feed.title
        symbolName = feed.symbolName
    }
}

public struct WidgetFeedQuery: EntityQuery {
    public init() {}

    public func entities(for identifiers: [String]) async throws -> [WidgetFeedEntity] {
        let feeds = PVWidgetsHost.dataSource?.feeds ?? []
        return identifiers.compactMap { id in feeds.first { $0.id.rawValue == id }.map(WidgetFeedEntity.init) }
    }

    public func suggestedEntities() async throws -> [WidgetFeedEntity] {
        (PVWidgetsHost.dataSource?.feeds ?? []).map(WidgetFeedEntity.init)
    }
}

/// What a person can change on a feed widget: which games, and how they are laid out.
public struct FeedWidgetIntent: WidgetConfigurationIntent {
    public static let title: LocalizedStringResource = "Games"
    public static let description = IntentDescription("Choose which games the widget shows and how they are laid out.")

    /// No choice means the widget's own default, so one intent serves a Recently Played
    /// widget and a Favorites widget.
    @Parameter(title: "Show")
    public var feed: WidgetFeedEntity?

    @Parameter(title: "Layout", default: .automatic)
    public var layout: WidgetLayoutOption

    public init() {}
}

/// Lets the system find this package's intents. An app's widget extension lists it in its own
/// `AppIntentsPackage.includedPackages`.
public struct PVWidgetsIntentsPackage: AppIntentsPackage {}
#endif
