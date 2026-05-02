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
        .library(name: "Afferent", targets: ["Afferent"]),
        .library(name: "Thalamus", targets: ["Thalamus"])
    ],
    targets: [
        .target(name: "Afferent"),
        .target(
            name: "Thalamus",
            dependencies: ["Afferent"]
        ),
        .testTarget(
            name: "AfferentConformanceTests",
            dependencies: ["Afferent"]
        ),
        .testTarget(
            name: "ThalamusTests",
            dependencies: ["Thalamus", "Afferent"]
        )
    ]
)
