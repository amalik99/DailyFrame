// swift-tools-version: 6.0
//
// Daily Frame — a minimal macOS menu bar wallpaper app.
// https://github.com/amalik99/DailyFrame
//
import PackageDescription

let package = Package(
    name: "DailyFrame",
    platforms: [
        .macOS(.v13) // MenuBarExtra and SMAppService both require macOS 13+.
    ],
    targets: [
        .executableTarget(
            name: "DailyFrame",
            path: "Sources/DailyFrame",
            swiftSettings: [
                // Keep Swift 5 language mode: the app is intentionally simple and
                // single-actor, and this avoids strict-concurrency noise for contributors.
                .swiftLanguageMode(.v5)
            ]
        ),
        .testTarget(
            name: "DailyFrameTests",
            dependencies: ["DailyFrame"],
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        ),
    ]
)
