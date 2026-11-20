#if canImport(AppKit)
import AppKit
import SwiftUI
import Testing
@testable import PVWidgets

/// Renders the feed view at real widget sizes. Set `PVWIDGETS_RENDER_DIR` to keep the PNGs.
@MainActor
@Suite struct FeedWidgetRenderTests {

    static let sizes: [(name: String, size: CGSize, small: Bool)] = [
        ("iphone-se-medium", CGSize(width: 292, height: 141), false),
        ("iphone-small", CGSize(width: 170, height: 170), true),
        ("iphone-medium", CGSize(width: 364, height: 170), false),
        ("iphone-large", CGSize(width: 364, height: 382), false),
        ("ipad-mini-large", CGSize(width: 305.5, height: 305.5), false),
        ("ipad-medium", CGSize(width: 342, height: 155), false),
        ("ipad-large", CGSize(width: 342, height: 342), false),
        ("ipad-extra-large", CGSize(width: 715.5, height: 342), false)
    ]

    static let titles = [
        "The Legend of Zelda: A Link to the Past", "Sonic the Hedgehog 2", "Super Metroid", "Chrono Trigger",
        "Castlevania: Symphony of the Night", "F-Zero", "EarthBound", "Street Fighter II Turbo: Hyper Fighting",
        "Mega Man X", "Final Fantasy VI", "Donkey Kong Country 2: Diddy's Kong Quest", "Kirby Super Star",
        "Star Fox", "Secret of Mana", "Contra III: The Alien Wars", "Pilotwings"
    ]
    static let badges = ["SNES", "GEN", "SNES", "SNES", "PSX", "SNES", "", "SNES", "SNES", "SNES", "SNES", "SNES", "N64", "SNES", "SNES", "SNES"]
    /// Box art comes in every shape: portrait, landscape, square.
    static let aspects: [CGFloat] = [0.7, 1.4, 1.0, 0.72, 1.0, 1.45, 0.7, 0.8]

    static func cover(index: Int) -> CGImage? {
        let aspect = aspects[index % aspects.count]
        let height = 300
        let width = Int(CGFloat(height) * aspect)
        guard let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        let hue = CGFloat(index % 8) / 8
        context.setFillColor(NSColor(hue: hue, saturation: 0.7, brightness: 0.85, alpha: 1).cgColor)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        context.setStrokeColor(NSColor.white.cgColor)
        context.setLineWidth(10)
        context.stroke(CGRect(x: 5, y: 5, width: width - 10, height: height - 10))
        return context.makeImage()
    }

    static func items(_ count: Int) -> [LoadedWidgetItem] {
        (0..<count).map { index in
            LoadedWidgetItem(
                item: WidgetItem(
                    id: "\(index)",
                    title: titles[index % titles.count],
                    subtitle: index % 3 == 0 ? "Slot \(index % 4 + 1)" : nil,
                    badge: badges[index % badges.count],
                    date: Date(timeIntervalSince1970: 1_800_000_000 - Double(index) * 5400),
                    launchURL: URL(string: "example://open?id=\(index)")
                ),
                // Every fifth game has no cover.
                artwork: index % 5 == 4 ? nil : cover(index: index)
            )
        }
    }

    static var neonTheme: WidgetTheme {
        var theme = WidgetTheme()
        theme.background = AnyView(Color(red: 0.04, green: 0.01, blue: 0.08))
        theme.cellFill = AnyShapeStyle(Color.white.opacity(0.06))
        theme.cellStroke = AnyShapeStyle(Color.cyan.opacity(0.35))
        theme.titleStyle = AnyShapeStyle(Color.white)
        theme.metaStyle = AnyShapeStyle(Color.cyan.opacity(0.9))
        theme.headerStyle = AnyShapeStyle(Color.pink)
        theme.badgeFill = AnyShapeStyle(LinearGradient(colors: [.pink, .purple], startPoint: .leading, endPoint: .trailing))
        theme.fontDesign = .rounded
        theme.metrics.cellPadding = 6
        return theme
    }

    func render(size: CGSize, small: Bool, style: WidgetLayoutStyle, count: Int, theme: WidgetTheme) -> CGImage? {
        let view = FeedWidgetView(
            feed: .recentlyPlayed,
            items: Self.items(count),
            style: style,
            prefersHero: small,
            theme: theme,
            now: Date(timeIntervalSince1970: 1_800_000_600)
        )
        .frame(width: size.width, height: size.height)
        .background(theme.background)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .environment(\.colorScheme, .dark)
        .environment(\.widgetLinksDisabled, true)
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        return renderer.cgImage
    }

    @Test func rendersEverySizeAndStyle() throws {
        let directory = ProcessInfo.processInfo.environment["PVWIDGETS_RENDER_DIR"].map { URL(fileURLWithPath: $0) }
        if let directory {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        }
        for device in Self.sizes {
            for style in [WidgetLayoutStyle.grid, .list] {
                for count in [0, 1, 3, 5, 16] {
                    for (themeName, theme) in [("plain", WidgetTheme()), ("neon", Self.neonTheme)] {
                        let image = try #require(
                            render(size: device.size, small: device.small, style: style, count: count, theme: theme),
                            "\(device.name) \(style) \(count)"
                        )
                        #expect(image.width == Int(device.size.width * 2))
                        if let directory {
                            let name = "\(device.name)-\(style.rawValue)-\(count)-\(themeName).png"
                            let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
                            try data?.write(to: directory.appendingPathComponent(name))
                        }
                    }
                }
            }
        }
    }
}
#endif
