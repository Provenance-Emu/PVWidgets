// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "PVWidgets",
    platforms: [.iOS(.v17), .tvOS(.v17), .macOS(.v14), .macCatalyst(.v17), .visionOS(.v1)],
    products: [
        .library(name: "PVWidgets", targets: ["PVWidgets"]),
        .library(name: "PVWidgetsLayout", targets: ["PVWidgetsLayout"])
    ],
    targets: [
        // Foundation only: the size arithmetic, so it can be tested anywhere.
        .target(name: "PVWidgetsLayout"),
        // SwiftUI, WidgetKit and AppIntents. No app code, no database: each app maps its own
        // data in through `WidgetDataSource`.
        .target(name: "PVWidgets", dependencies: ["PVWidgetsLayout"]),
        .testTarget(name: "PVWidgetsLayoutTests", dependencies: ["PVWidgetsLayout"]),
        .testTarget(name: "PVWidgetsTests", dependencies: ["PVWidgets"])
    ]
)
