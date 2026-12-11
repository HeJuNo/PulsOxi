// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "PulsOxiKit",
    platforms: [.iOS(.v26), .macOS(.v15)],
    products: [
        .library(name: "PulsOxiKit", targets: ["PulsOxiKit"])
    ],
    targets: [
        .target(name: "PulsOxiKit"),
        .testTarget(name: "PulsOxiKitTests", dependencies: ["PulsOxiKit"])
    ]
)
