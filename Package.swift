// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "HK_Terminal",
    platforms: [.macOS(.v13)],
    dependencies: [
        // 1.18.x is the newest SwiftTerm line that still builds with Swift 5.9 / Xcode 15.
        .package(url: "https://github.com/migueldeicaza/SwiftTerm", .upToNextMinor(from: "1.18.0"))
    ],
    targets: [
        .executableTarget(
            name: "HK_Terminal",
            dependencies: ["SwiftTerm"],
            path: "Sources/HK_Terminal"
        )
    ]
)
