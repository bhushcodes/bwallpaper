// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "bwallpaper",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "bwallpaperCore", targets: ["bwallpaperCore"]),
        .executable(name: "bwallpaper", targets: ["bwallpaper"])
    ],
    targets: [
        .target(
            name: "bwallpaperCore",
            dependencies: [],
            swiftSettings: [
                .enableUpcomingFeature("BareSlashRegexLiterals")
            ]
        ),
        .executableTarget(
            name: "bwallpaper",
            dependencies: ["bwallpaperCore"],
            swiftSettings: [
                .enableUpcomingFeature("BareSlashRegexLiterals")
            ]
        ),
        .testTarget(
            name: "bwallpaperTests",
            dependencies: ["bwallpaperCore"]
        )
    ]
)
