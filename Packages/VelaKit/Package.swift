// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "VelaKit",
    defaultLocalization: "en",
    platforms: [.macOS(.v26)],
    products: [
        .library(name: "VelaCore", targets: ["VelaCore"]),
        .library(name: "VelaSystem", targets: ["VelaSystem"]),
        .library(name: "VelaUI", targets: ["VelaUI"]),
    ],
    targets: [
        .target(name: "VelaCore"),
        .target(name: "VelaSystem", dependencies: ["VelaCore"]),
        .target(name: "VelaUI", dependencies: ["VelaCore"]),
        .testTarget(name: "VelaCoreTests", dependencies: ["VelaCore"]),
        .testTarget(name: "VelaSystemTests", dependencies: ["VelaSystem"], resources: [.copy("Fixtures")]),
        .testTarget(name: "VelaUITests", dependencies: ["VelaUI"]),
    ],
    swiftLanguageModes: [.v6]
)
