// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "NextUp",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "NextUpCore",
            targets: ["NextUpCore"]
        ),
        .executable(
            name: "NextUp",
            targets: ["NextUp"]
        )
    ],
    targets: [
        .target(
            name: "NextUpCore",
            path: "Sources/NextUpCore"
        ),
        .executableTarget(
            name: "NextUp",
            dependencies: ["NextUpCore"],
            path: "Sources/NextUp",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("EventKit"),
                .linkedFramework("ServiceManagement"),
                .linkedFramework("SwiftUI")
            ]
        ),
        .testTarget(
            name: "NextUpTests",
            dependencies: ["NextUpCore"],
            path: "Tests/NextUpTests"
        )
    ]
)
