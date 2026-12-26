// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "RecordingToGuide",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "GuideKit", targets: ["GuideKit"]),
        .executable(name: "rtg", targets: ["rtg"]),
    ],
    targets: [
        .target(name: "GuideKit"),
        .executableTarget(
            name: "rtg",
            dependencies: ["GuideKit"],
            exclude: ["Info.plist"],
            linkerSettings: [
                .unsafeFlags([
                    "-Xlinker", "-sectcreate",
                    "-Xlinker", "__TEXT",
                    "-Xlinker", "__info_plist",
                    "-Xlinker", "Sources/rtg/Info.plist",
                ]),
            ]
        ),
        .testTarget(name: "GuideKitTests", dependencies: ["GuideKit"]),
    ]
)
