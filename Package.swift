// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "NoteMac",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "NoteMac", targets: ["NoteMac"])
    ],
    targets: [
        .executableTarget(
            name: "NoteMac",
            path: "Sources/NoteMac",
            resources: [
                .copy("Resources/AppIcon.icns"),
                .copy("Resources/logo.png")
            ]
        )
    ]
)
