// swift-tools-version: 6.4

import Foundation
import PackageDescription

/// To work on both at once: `FYRE_SWIFTUI=../fyre-swiftui swift test`
let client: Package.Dependency = if let folder = ProcessInfo.processInfo.environment["FYRE_SWIFTUI"] {
    .package(name: "fyre-swiftui", path: folder)
} else {
    .package(url: "https://github.com/fyre-project/fyre-swiftui", branch: "main")
}

let package = Package(
    name: "fyre-swiftui-mapkit",
    platforms: [.iOS(.v26), .macOS(.v26), .tvOS(.v26), .watchOS(.v26), .visionOS(.v26)],
    products: [
        .library(name: "FyreMapKit", targets: ["FyreMapKit"]),
    ],
    dependencies: [client],
    targets: [
        .target(
            name: "FyreMapKit",
            dependencies: [
                .product(name: "FyreBridge", package: "fyre-swiftui"),
                .product(name: "FyreSwiftUI", package: "fyre-swiftui"),
            ]
        ),
        .testTarget(
            name: "FyreMapKitTests",
            dependencies: [
                "FyreMapKit",
                .product(name: "FyreBridge", package: "fyre-swiftui"),
                .product(name: "FyreCraneMock", package: "fyre-swiftui"),
                .product(name: "FyreSwiftUI", package: "fyre-swiftui"),
                .product(name: "FyreTestSupport", package: "fyre-swiftui"),
            ]
        ),
    ]
)
