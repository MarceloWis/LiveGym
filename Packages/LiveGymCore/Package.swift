// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "LiveGymCore",
    platforms: [
        .iOS(.v18),
        .watchOS(.v11),
        .macOS(.v15)
    ],
    products: [
        .library(
            name: "LiveGymDomain",
            targets: ["LiveGymDomain"]
        ),
        .library(
            name: "LiveGymCore",
            targets: ["LiveGymCore"]
        )
    ],
    targets: [
        .target(
            name: "LiveGymDomain",
            path: "Sources/LiveGymDomain"
        ),
        .target(
            name: "LiveGymCore",
            dependencies: ["LiveGymDomain"],
            path: "Sources/LiveGymCore"
        ),
        .testTarget(
            name: "LiveGymDomainTests",
            dependencies: ["LiveGymDomain"],
            path: "Tests/LiveGymDomainTests"
        )
    ]
)
