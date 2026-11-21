// swift-tools-version: 6.2
import PackageDescription

// SW-1: every Swift target runs in Swift 6 mode with nonisolated async functions
// running on their caller's actor.
let swiftSettings: [SwiftSetting] = [
    .enableUpcomingFeature("NonisolatedNonsendingByDefault")
]

let package = Package(
    name: "KokoSpaces",
    platforms: [.macOS(.v26)],
    // KokoSpaces keeps the product SwiftPM makes for an executable target.
    products: [
        .executable(name: "koko", targets: ["KokoCLI"])
    ],
    targets: [
        .target(
            name: "KokoCore",
            swiftSettings: swiftSettings
        ),
        .target(
            name: "CKokoPrivate"
        ),
        .target(
            name: "KokoPlatform",
            dependencies: ["KokoCore", "CKokoPrivate"],
            swiftSettings: swiftSettings
        ),
        .executableTarget(
            name: "KokoSpaces",
            dependencies: ["KokoCore", "KokoPlatform"],
            // SW-2: only the app target is main-actor by default.
            swiftSettings: swiftSettings + [.defaultIsolation(MainActor.self)]
        ),
        .executableTarget(
            name: "KokoCLI",
            dependencies: ["KokoCore", "KokoPlatform"],
            swiftSettings: swiftSettings
        ),
        .testTarget(
            name: "KokoCoreTests",
            dependencies: ["KokoCore"],
            swiftSettings: swiftSettings
        ),
        .testTarget(
            name: "KokoPlatformTests",
            dependencies: ["KokoCore", "KokoPlatform"],
            swiftSettings: swiftSettings
        ),
    ],
    swiftLanguageModes: [.v6]
)
