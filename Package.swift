// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "QSLnote",
    defaultLocalization: "ja",
    platforms: [
        .macOS(.v14),
        .iOS(.v17)
    ],
    products: [
        .library(
            name: "QSLnoteCore",
            targets: ["QSLnoteCore"]
        ),
        .library(
            name: "QSLnoteShared",
            targets: ["QSLnoteShared"]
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
        .target(
            name: "QSLnoteShared",
            dependencies: ["QSLnoteCore"]
        ),
        .executableTarget(
            name: "QSLnote",
            dependencies: ["QSLnoteCore", "QSLnoteShared"]
        ),
        .testTarget(
            name: "QSLnoteCoreTests",
            dependencies: ["QSLnoteCore"]
        )
    ]
)
