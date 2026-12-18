// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "VolumeCleaner",
    defaultLocalization: "en",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "VolumeCleanerCore", targets: ["VolumeCleanerCore"]),
        .executable(name: "vclean", targets: ["vclean"]),
    ],
    dependencies: [
        .package(url: "https://github.com/apple/swift-argument-parser.git", from: "1.5.0"),
    ],
    targets: [
        // Platform-neutral engine: scanning, the cleanup catalog and the cleaner.
        // No AppKit/SwiftUI here so it can back a CLI on Linux and Windows later.
        .target(
            name: "VolumeCleanerCore",
            dependencies: [.target(name: "CFTS", condition: .when(platforms: [.linux]))],
            // Translations of the text the app shows (catalog descriptions, tips…).
            resources: [.process("Resources")]
        ),
        // Exposes fts(3), which Swift's Glibc module leaves out.
        .target(name: "CFTS"),
        .executableTarget(
            name: "vclean",
            dependencies: [
                "VolumeCleanerCore",
                .product(name: "ArgumentParser", package: "swift-argument-parser"),
            ]
        ),
        .testTarget(name: "VolumeCleanerCoreTests", dependencies: ["VolumeCleanerCore"]),
    ]
)
