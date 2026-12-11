// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "CleanMac",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "CleanMacCore",
            targets: ["CleanMacCore"]
        ),
        .executable(
            name: "CleanMac",
            targets: ["CleanMac"]
        ),
        .executable(
            name: "CleanMacTests",
            targets: ["CleanMacTests"]
        )
    ],
    targets: [
        .target(
            name: "CleanMacCore",
            path: "Sources/CleanMacCore",
            linkerSettings: [
                .linkedFramework("IOKit"),
                .linkedFramework("AppKit"),
                .linkedFramework("CoreWLAN"),
                .linkedFramework("Security")
            ]
        ),
        .executableTarget(
            name: "CleanMac",
            dependencies: ["CleanMacCore"],
            path: "Sources/CleanMac"
        ),
        .executableTarget(
            name: "CleanMacTests",
            dependencies: ["CleanMacCore"],
            path: "Tests/CleanMacTests"
        )
    ]
)
