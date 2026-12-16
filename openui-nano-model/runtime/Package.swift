// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "NanoModel",
    platforms: [.watchOS(.v10), .macOS(.v14)],
    products: [.library(name: "NanoModel", targets: ["NanoModel"])],
    dependencies: [.package(path: "../../openui-watch")],
    targets: [
        // Made by build_llama.sh.
        .binaryTarget(name: "LlamaC", path: "llama.xcframework"),
        .target(name: "NanoModel", dependencies: ["LlamaC", .product(name: "OpenUIWatch", package: "openui-watch")],
                resources: [.copy("Resources/openui.gbnf")]),
        .executableTarget(name: "nano-bench", dependencies: ["NanoModel"]),
    ]
)
