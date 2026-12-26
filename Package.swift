// swift-tools-version: 5.10
import PackageDescription
let package = Package(
    name: "SessionViewer", platforms: [.macOS(.v14)],
    products: [
        .library(name: "SessionCore", targets: ["SessionCore"]),
        .library(name: "SessionUI", targets: ["SessionUI"]),
        .executable(name: "SessionViewer", targets: ["SessionViewerApp"])
    ],
    dependencies: [.package(url: "https://github.com/swiftlang/swift-markdown.git", exact: "0.5.0")],
    targets: [
        .target(name: "SessionCore"),
        .target(name: "SessionUI", dependencies: ["SessionCore", .product(name: "Markdown", package: "swift-markdown")]),
        .executableTarget(name: "SessionViewerApp", dependencies: ["SessionUI"]),
        .executableTarget(name: "ViewerChecks", dependencies: ["SessionCore","SessionUI"], path: "Tests/SessionCoreTests")
    ]
)
