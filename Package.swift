// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Afferent",
    platforms: [
        .iOS(.v17),
        .macOS(.v14),
        .watchOS(.v10),
        .tvOS(.v17),
        .visionOS(.v1)
    ],
    products: [
        .library(name: "Afferent", targets: ["Afferent"])
    ],
    targets: [
        .target(name: "Afferent"),
        .testTarget(
            name: "AfferentConformanceTests",
            dependencies: ["Afferent"]
        )
    ]
)
