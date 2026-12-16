// swift-tools-version:6.2
import PackageDescription

let package = Package(
    name: "WristRenderer",
    platforms: [.watchOS(.v11), .iOS(.v18), .macOS(.v15)],
    products: [.library(name: "WristRenderer", targets: ["WristRenderer"])],
    targets: [
        // Vendored, see Sources/OpenUILang/VENDORED.md.
        .target(name: "OpenUILang", exclude: ["LICENSE", "VENDORED.md"], swiftSettings: [.swiftLanguageMode(.v5)]),
        .target(name: "WristRenderer", dependencies: ["OpenUILang"], resources: [.process("Resources")]),
        .testTarget(name: "WristRendererTests", dependencies: ["WristRenderer"]),
    ]
)
