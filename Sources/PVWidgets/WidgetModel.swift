import Foundation

/// One game as a feed widget shows it. App-neutral: each app maps its own stored data into this.
public struct WidgetItem: Identifiable, Hashable, Sendable {
    public var id: String
    public var title: String
    /// A second line for lists, such as "Slot 2" or a platform name.
    public var subtitle: String?
    /// A short label drawn as a pill, such as a system abbreviation.
    public var badge: String?
    /// The cover image file, readable by the widget extension (in the app group container).
    public var artworkURL: URL?
    /// Last played, saved or added, whichever the feed sorts by.
    public var date: Date?
    /// Opened when the game is tapped. A game without one is drawn dimmed.
    public var launchURL: URL?

    public init(
        id: String,
        title: String,
        subtitle: String? = nil,
        badge: String? = nil,
        artworkURL: URL? = nil,
        date: Date? = nil,
        launchURL: URL? = nil
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.badge = badge
        self.artworkURL = artworkURL
        self.date = date
        self.launchURL = launchURL
    }
}

/// A list of games an app can supply: recents, favorites and so on.
public struct WidgetFeed: Identifiable, Hashable, Sendable {

    /// Names a feed. The well-known ones below are shared so the three apps agree; an app may add its own.
    public struct ID: RawRepresentable, Hashable, Sendable, ExpressibleByStringLiteral {
        public var rawValue: String
        public init(rawValue: String) { self.rawValue = rawValue }
        public init(stringLiteral value: String) { self.rawValue = value }

        public static let recentlyPlayed: ID = "recentlyPlayed"
        public static let favorites: ID = "favorites"
        /// Games with a save to resume ("continues").
        public static let continues: ID = "continues"
        public static let recentlyAdded: ID = "recentlyAdded"
        /// Games last played on another of the person's devices.
        public static let continueElsewhere: ID = "continueElsewhere"
    }

    public var id: ID
    public var title: String
    /// SF Symbol shown beside the title.
    public var symbolName: String
    /// Shown in the widget when the feed has no games.
    public var emptyMessage: String

    public init(id: ID, title: String, symbolName: String, emptyMessage: String) {
        self.id = id
        self.title = title
        self.symbolName = symbolName
        self.emptyMessage = emptyMessage
    }

    public static let recentlyPlayed = WidgetFeed(
        id: .recentlyPlayed, title: "Recently Played", symbolName: "clock.arrow.circlepath", emptyMessage: "Play a game to see it here"
    )
    public static let favorites = WidgetFeed(
        id: .favorites, title: "Favorites", symbolName: "star.fill", emptyMessage: "Favorite a game to see it here"
    )
    public static let continues = WidgetFeed(
        id: .continues, title: "Continue", symbolName: "play.circle.fill", emptyMessage: "Save a game to continue it here"
    )
    public static let recentlyAdded = WidgetFeed(
        id: .recentlyAdded, title: "Recently Added", symbolName: "square.and.arrow.down", emptyMessage: "Add a game to see it here"
    )
    public static let continueElsewhere = WidgetFeed(
        id: .continueElsewhere, title: "Continue Elsewhere", symbolName: "arrow.triangle.2.circlepath", emptyMessage: "Nothing from your other devices yet"
    )
}

/// What an app supplies to the widgets. Called in the widget extension's process, so it must
/// only read what the extension can reach (the app group), and should be quick.
public protocol WidgetDataSource: Sendable {
    /// The feeds this app has, in the order the edit screen lists them.
    var feeds: [WidgetFeed] { get }
    /// Up to `limit` games of a feed, first one most prominent.
    func items(for feed: WidgetFeed.ID, limit: Int) -> [WidgetItem]
}

/// The app's data source and look, set once when the widget extension starts.
public enum PVWidgetsHost {
    private static let lock = NSLock()
    private static var storedDataSource: (any WidgetDataSource)?
    private static var storedTheme = WidgetTheme()

    /// Call from the `WidgetBundle`'s `init`, before any widget is drawn.
    public static func configure(dataSource: any WidgetDataSource, theme: WidgetTheme = WidgetTheme()) {
        lock.lock()
        defer { lock.unlock() }
        storedDataSource = dataSource
        storedTheme = theme
    }

    public static var dataSource: (any WidgetDataSource)? {
        lock.lock()
        defer { lock.unlock() }
        return storedDataSource
    }

    public static var theme: WidgetTheme {
        lock.lock()
        defer { lock.unlock() }
        return storedTheme
    }

    /// The feed with this id, if the app supplies it.
    public static func feed(_ id: WidgetFeed.ID) -> WidgetFeed? {
        dataSource?.feeds.first { $0.id == id }
    }
}
