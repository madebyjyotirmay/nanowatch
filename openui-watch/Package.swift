// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "OpenUIWatch",
    platforms: [.watchOS(.v10), .iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "OpenUIWatch", targets: ["OpenUIWatch"]),
        .library(name: "OpenUIWatchSchema", targets: ["OpenUIWatchSchema"]),
    ],
    targets: [
        // Vendored, see Sources/OpenUILang/VENDORED.md.
        .target(name: "OpenUILang", exclude: ["LICENSE", "VENDORED.md"], swiftSettings: [.swiftLanguageMode(.v5)]),
        // Lives in Schema/ so components.json exists once, at the path other tools read.
        .target(name: "OpenUIWatchSchema", path: "Schema", resources: [.copy("components.json"), .copy("examples")]),
        .target(name: "OpenUIWatch", dependencies: ["OpenUILang", "OpenUIWatchSchema"]),
        .executableTarget(name: "openui-watch-check", dependencies: ["OpenUIWatch"]),
        .testTarget(name: "OpenUIWatchTests", dependencies: ["OpenUIWatch"]),
    ]
)
