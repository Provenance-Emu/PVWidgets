import SwiftUI

/// An app's look for the feed widgets. The defaults follow the system's light and dark colours.
public struct WidgetTheme: @unchecked Sendable {
    /// Drawn behind the whole widget.
    public var background: AnyView = AnyView(Color.clear.background(.fill.tertiary))
    /// Fill and outline of a grid cell's card. `nil` draws no card.
    public var cellFill: AnyShapeStyle?
    public var cellStroke: AnyShapeStyle?
    public var cellCornerRadius: CGFloat = 12
    public var coverCornerRadius: CGFloat = 8
    /// Behind a cover that is missing.
    public var coverPlaceholderFill: AnyShapeStyle = AnyShapeStyle(.quaternary)
    public var titleStyle: AnyShapeStyle = AnyShapeStyle(.primary)
    public var metaStyle: AnyShapeStyle = AnyShapeStyle(.secondary)
    /// Feed name and icon above the games.
    public var headerStyle: AnyShapeStyle = AnyShapeStyle(.secondary)
    public var badgeFill: AnyShapeStyle = AnyShapeStyle(.tint)
    public var badgeTextStyle: AnyShapeStyle = AnyShapeStyle(.white)
    /// Outline of the single-game tile. `nil` draws none.
    public var heroStroke: AnyShapeStyle?
    public var fontDesign: Font.Design = .default
    /// Whether the feed's name shows above the games when there is room.
    public var showsHeader = true
    /// Spacing and minimum sizes the layout is worked out from.
    public var metrics = WidgetLayoutMetrics()

    public init() {}
}
