// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "VATTests",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "t_vat", targets: ["VATTests"]),
    ],
    dependencies: [
        .package(path: ".."),
        .package(url: "https://github.com/swift-tooling/TestFlows.git", branch: "master"),
    ],
    targets: [
        .executableTarget(
            name: "VATTests",
            dependencies: [
                .product(name: "VAT", package: "vat"),
                .product(name: "TestFlows", package: "TestFlows"),
            ]
        ),
    ]
)
