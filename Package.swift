// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "MacBar",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "MacBar", targets: ["MacBar"])
    ],
    targets: [
        .executableTarget(
            name: "MacBar",
            path: "Sources/MacBar",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("CoreAudio"),
                .linkedFramework("AudioToolbox"),
                .linkedFramework("IOKit"),
                .linkedFramework("CoreWLAN"),
                .linkedFramework("IOBluetooth"),
                .linkedFramework("Carbon"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("ApplicationServices"),
                .linkedFramework("ScreenCaptureKit")
            ]
        )
    ]
)
