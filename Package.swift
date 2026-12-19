// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "vat",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        // `vat 121`: gross, VAT and net for an amount (21% by default)
        .executable(
            name: "vat",
            targets: ["VATCLI"]
        ),
        .library(
            name: "VAT",
            targets: ["VAT"]
        ),
    ],
    dependencies: [
        .package(url: "https://github.com/swift-lco/Arguments.git", branch: "master"),
    ],
    targets: [
        // no dependencies: Decimal arithmetic only
        .target(
            name: "VAT"
        ),
        .executableTarget(
            name: "VATCLI",
            dependencies: [
                "VAT",
                .product(name: "Arguments", package: "Arguments"),
            ]
        ),
    ]
)
