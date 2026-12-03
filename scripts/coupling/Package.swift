// swift-tools-version: 6.2

import PackageDescription

// A package of its own so that the app's package takes no dependency on
// indexstore-db. scripts/health.sh --coupling builds and runs it.
let package = Package(
    name: "coupling",
    platforms: [.macOS(.v15)],
    dependencies: [
        // The swift-6.4.2-RELEASE tag, matching the toolchain that writes the index store.
        .package(
            url: "https://github.com/swiftlang/indexstore-db.git",
            revision: "64aa0b26913249c4e7c21d351a215fba02702003"
        )
    ],
    targets: [
        .executableTarget(
            name: "coupling",
            dependencies: [.product(name: "IndexStore", package: "indexstore-db")]
        )
    ]
)
