import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import PVWidgetsUI

@Suite struct WidgetArtworkLoaderTests {

    @Test func budgetFollowsTheDrawnSize() {
        // A 100 pt cover at 3x needs 300 px.
        #expect(WidgetArtworkLoader.pixelBudget(longestEdge: 100, count: 4) == 300)
    }

    @Test func budgetNeverExceedsTheCap() {
        #expect(WidgetArtworkLoader.pixelBudget(longestEdge: 900, count: 1) == WidgetArtworkLoader.maximumPixelSize)
    }

    @Test func budgetShrinksWhenManyCoversShareTheMemory() {
        let budget = WidgetArtworkLoader.pixelBudget(longestEdge: 300, count: 32)
        #expect(budget < 900)
        #expect(budget * budget * 4 * 32 <= WidgetArtworkLoader.totalDecodedBytes)
    }

    @Test func decodesNoLargerThanAsked() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("pvwidgets-\(UUID().uuidString).png")
        defer { try? FileManager.default.removeItem(at: url) }
        let context = try #require(CGContext(
            data: nil, width: 800, height: 1200, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        let image = try #require(context.makeImage())
        let destination = try #require(CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, image, nil)
        #expect(CGImageDestinationFinalize(destination))

        let small = try #require(WidgetArtworkLoader.image(at: url, maxPixelSize: 300))
        #expect(max(small.width, small.height) == 300)
        let untouched = try #require(WidgetArtworkLoader.image(at: url, maxPixelSize: 4000))
        #expect(untouched.height == 1200)
    }

    @Test func aMissingFileIsNoImage() {
        #expect(WidgetArtworkLoader.image(at: URL(fileURLWithPath: "/nonexistent/cover.jpg"), maxPixelSize: 300) == nil)
    }
}

@Suite struct WidgetMetaLineTests {
    @Test func aDateInTheFutureDoesNotReadAsTheFuture() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let text = WidgetMetaLine.relativeText(for: now.addingTimeInterval(600), now: now)
        #expect(!text.lowercased().hasPrefix("in "))
    }
}
