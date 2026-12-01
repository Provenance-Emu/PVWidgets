// swift-tools-version:5.9
import Foundation
import PackageDescription

// A version tag resolves to the prebuilt XCFrameworks from that tag's GitHub release;
// `main` always builds from source. The release workflow fills this in on the tagged
// commit only, so it stays `nil` on every branch.
// Set PV_BUILD_FROM_SOURCE=1 to build a tagged version from source instead.
let binaryRelease: (version: String, checksums: [String: String])? = ("0.1.3", ["PVWidgetsLayout": "fdeb81df08cffa43b3bdd184a3ab5f2b38ee3f5ca563d7cef5d21e6e0297c0c1", "PVWidgetsUI": "010d571c6956b1f8c70ddb63095797c3aff71def0bf3a75672da07d892af07e6"])

let environment = ProcessInfo.processInfo.environment
let buildFromSource = binaryRelease == nil || environment["PV_BUILD_FROM_SOURCE"] != nil
// The release workflow builds the frameworks it publishes from dynamic products, one
// module at a time, and names the ones already built so later modules link them
// instead of compiling them in again.
let buildingRelease = environment["PV_XCFRAMEWORK_BUILD"] != nil
let libraryType: Product.Library.LibraryType? = buildingRelease ? .dynamic : nil
let prebuilt = Set((environment["PV_XCFRAMEWORK_PREBUILT"] ?? "").split(separator: " ").map(String.init))

let module: (Target) -> Target = { source in
    prebuilt.contains(source.name)
        ? .binaryTarget(name: source.name, path: ".xcframework-build/\(source.name).xcframework")
        : source
}
// A product made only of a prebuilt framework cannot ask for a linkage type.
let libraryTypeFor: (String) -> Product.Library.LibraryType? = { module in
    prebuilt.contains(module) ? nil : libraryType
}

// WidgetKit discovers these App Intents in the consuming extension. Keeping their
// parameter wrappers in Swift source also preserves a loadable public module interface.
let widgetTarget = Target.target(name: "PVWidgets", dependencies: ["PVWidgetsLayout", "PVWidgetsUI"])

let sourceTargets: [Target] = [
    module(.target(name: "PVWidgetsLayout")),
    module(.target(name: "PVWidgetsUI", dependencies: ["PVWidgetsLayout"])),
    widgetTarget
] + (buildingRelease ? [] : [
    .testTarget(name: "PVWidgetsLayoutTests", dependencies: ["PVWidgetsLayout"]),
    .testTarget(name: "PVWidgetsTests", dependencies: ["PVWidgets", "PVWidgetsUI"])
])

let binaryTargets: [Target] = binaryRelease.map { release in
    release.checksums.sorted { $0.key < $1.key }.map { module, checksum in
        .binaryTarget(
            name: module,
            url: "https://github.com/Provenance-Emu/PVWidgets/releases/download/\(release.version)/\(module).xcframework.zip",
            checksum: checksum
        )
    }
} ?? []

let package = Package(
    name: "PVWidgets",
    platforms: [
        .iOS(.v17),
        .tvOS(.v17),
        .macCatalyst(.v17),
        .macOS(.v14),
        .visionOS(.v1),
        .watchOS(.v10)
    ],
    // Product names are the same in both modes, so consumers never change.
    products: [
        .library(name: "PVWidgetsLayout", type: buildFromSource ? libraryTypeFor("PVWidgetsLayout") : nil,
                 targets: ["PVWidgetsLayout"]),
        .library(name: "PVWidgets", targets: ["PVWidgets"])
    ] + (buildingRelease ? [
        .library(name: "PVWidgetsUI", type: libraryTypeFor("PVWidgetsUI"), targets: ["PVWidgetsUI"])
    ] : []),
    targets: buildFromSource ? sourceTargets : binaryTargets + [widgetTarget]
)
