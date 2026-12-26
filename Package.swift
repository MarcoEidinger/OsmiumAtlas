// swift-tools-version:6.0

import PackageDescription

let package = Package(
    name: "OsmiumAtlas",
    platforms: [.macOS(.v12)],
    products: [
        .executable(name: "iosdevdirectory", targets: ["OsmiumAtlas"]),
    ],
    dependencies: [
        .package(url: "https://github.com/apple/swift-argument-parser.git", from: "1.5.0"),
        .package(url: "https://github.com/SwiftyBeaver/SwiftyBeaver.git", from: "2.1.0"),
        .package(url: "https://github.com/nmdias/FeedKit.git", from: "10.0.0"),
    ],
    targets: [
        .executableTarget(
            name: "OsmiumAtlas",
            dependencies: ["OsmiumAtlasFramework", "Logging", .product(name: "ArgumentParser", package: "swift-argument-parser")]
        ),
        .target(
            name: "OsmiumAtlasFramework",
            dependencies: ["Logging", "FeedKit"]
        ),
        .target(
            name: "Logging",
            dependencies: ["SwiftyBeaver"]
        ),
        .testTarget(
            name: "OsmiumAtlasFrameworkTests",
            dependencies: ["OsmiumAtlasFramework"]
        ),
    ],
    swiftLanguageModes: [.v6]
)
