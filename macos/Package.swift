// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "FerryClip",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "FerryClip", targets: ["FerryClip"]),
    ],
    targets: [
        // Wire protocol, identity, pairing and the TLS server. No UI code.
        .target(name: "FerryClipCore", path: "Sources/FerryClipCore"),
        // AppKit shell + SwiftUI pages.
        .executableTarget(name: "FerryClip", dependencies: ["FerryClipCore"], path: "Sources/FerryClip"),
        // Headless harness for protocol testing against real clients. Not shipped.
        .executableTarget(name: "FerryClipDevServer", dependencies: ["FerryClipCore"], path: "Sources/FerryClipDevServer"),
        .testTarget(name: "FerryClipCoreTests", dependencies: ["FerryClipCore"], path: "Tests/FerryClipCoreTests"),
    ]
)
