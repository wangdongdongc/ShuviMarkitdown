// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "ShuviMarkitdown",
    platforms: [
        .macOS(.v13),
    ],
    products: [
        .library(name: "ShuviMarkitdown", targets: ["ShuviMarkitdown"]),
    ],
    dependencies: [
        .package(url: "https://github.com/weichsel/ZIPFoundation.git", from: "0.9.19"),
        .package(url: "https://github.com/wangdongdongc/html-to-markdown-swift.git", branch: "main"),
    ],
    targets: [
        .target(
            name: "ShuviMarkitdown",
            dependencies: [
                "ZIPFoundation",
                .product(name: "HTMLToMarkdown", package: "html-to-markdown-swift"),
            ],
            path: "Sources/ShuviMarkitdown"
        ),
        .executableTarget(
            name: "ShuviMarkitdownTests",
            dependencies: ["ShuviMarkitdown"],
            path: "Tests/ShuviMarkitdownTests",
            exclude: ["__files"]
        ),
    ]
)
