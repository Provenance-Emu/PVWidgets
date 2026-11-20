import Foundation
import CoreGraphics
import ImageIO

/// A game plus its cover, decoded to the size it is drawn at.
public struct LoadedWidgetItem: Identifiable {
    public var item: WidgetItem
    public var artwork: CGImage?
    public var id: String { item.id }

    public init(item: WidgetItem, artwork: CGImage? = nil) {
        self.item = item
        self.artwork = artwork
    }
}

/// Decodes covers straight to a pixel budget, so a widget never holds a full-size image.
public enum WidgetArtworkLoader {

    /// Widgets are killed around 30 MB. All covers of one widget together stay under this.
    static let totalDecodedBytes = 12 * 1024 * 1024
    /// No screen draws a widget cover at more than this.
    static let maximumPixelSize = 1024
    /// Assumed screen scale: the provider is not told the real one, and 3 is the largest.
    static let assumedScale: CGFloat = 3

    /// The longest-edge pixel size for covers drawn `longestEdge` points long, `count` at a time.
    public static func pixelBudget(longestEdge: CGFloat, count: Int) -> Int {
        let wanted = Int((longestEdge * assumedScale).rounded(.up))
        let perImage = totalDecodedBytes / max(1, count)
        // Worst case is a square image at four bytes a pixel.
        let memoryCap = Int(Double(perImage / 4).squareRoot())
        return max(64, min(wanted, memoryCap, maximumPixelSize))
    }

    /// The image at `url`, no larger than `maxPixelSize` on its longest edge. Never enlarges.
    public static func image(at url: URL, maxPixelSize: Int) -> CGImage? {
        let sourceOptions = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithURL(url as CFURL, sourceOptions) else { return nil }
        let options = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize
        ] as CFDictionary
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options)
    }

    /// Loads the covers of `items`, each to `maxPixelSize`.
    public static func load(_ items: [WidgetItem], maxPixelSize: Int) -> [LoadedWidgetItem] {
        items.map { item in
            LoadedWidgetItem(item: item, artwork: item.artworkURL.flatMap { image(at: $0, maxPixelSize: maxPixelSize) })
        }
    }
}
