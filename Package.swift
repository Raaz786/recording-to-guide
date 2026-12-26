// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "RecordingToGuide",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "GuideKit", targets: ["GuideKit"]),
    ],
    targets: [
        .target(name: "GuideKit"),
        .testTarget(name: "GuideKitTests", dependencies: ["GuideKit"]),
    ]
)
