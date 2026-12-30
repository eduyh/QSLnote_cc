// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "QSLnote",
    defaultLocalization: "ja",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "QSLnoteCore",
            targets: ["QSLnoteCore"]
        ),
        .executable(
            name: "QSLnote",
            targets: ["QSLnote"]
        )
    ],
    targets: [
        .target(
            name: "QSLnoteCore",
            linkerSettings: [
                .linkedLibrary("sqlite3")
            ]
        ),
        .executableTarget(
            name: "QSLnote",
            dependencies: ["QSLnoteCore"]
        ),
        .testTarget(
            name: "QSLnoteCoreTests",
            dependencies: ["QSLnoteCore"]
        )
    ]
)
