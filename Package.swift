// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "PasteO",
    platforms: [.macOS(.v13)],
    targets: [
        .target(name: "PasteOCore"),
        .executableTarget(name: "PasteO", dependencies: ["PasteOCore"]),
        .testTarget(name: "PasteOCoreTests", dependencies: ["PasteOCore"]),
    ]
)
