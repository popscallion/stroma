// swift-tools-version:5.9
// stroma: shared pieces for small background macOS helpers (README.md). Apple frameworks only, no third-party code.
import PackageDescription

let package = Package(
    name: "stroma",
    platforms: [.macOS(.v13)],
    products: [.library(name: "Stroma", targets: ["Stroma"])],
    targets: [.target(name: "Stroma"), .testTarget(name: "StromaTests", dependencies: ["Stroma"])]
)
