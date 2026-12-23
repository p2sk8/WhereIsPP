// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "WhereIsPP",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "WhereIsPPCore",
            targets: ["WhereIsPPCore"]
        ),
        .executable(
            name: "WhereIsPP",
            targets: ["WhereIsPP"]
        )
    ],
    targets: [
        .target(
            name: "WhereIsPPCore",
            path: "Sources/WhereIsPPCore"
        ),
        .executableTarget(
            name: "WhereIsPP",
            dependencies: ["WhereIsPPCore"],
            path: "Sources/WhereIsPP"
        ),
        .testTarget(
            name: "WhereIsPPTests",
            dependencies: ["WhereIsPPCore"],
            path: "Tests/WhereIsPPTests"
        )
    ]
)
