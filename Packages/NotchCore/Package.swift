// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "NotchCore",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "NotchCore", type: .static, targets: ["NotchCore"]),
    ],
    dependencies: [
        .package(url: "https://github.com/batoulapps/adhan-swift", exact: "1.5.0"),
    ],
    targets: [
        .target(name: "NotchCore", dependencies: [
            .product(name: "Adhan", package: "adhan-swift"),
        ]),
        .testTarget(name: "NotchCoreTests", dependencies: ["NotchCore"]),
    ]
)
