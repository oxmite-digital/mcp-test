// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "StorageFixCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "StorageFixCore", targets: ["StorageFixCore"])],
    targets: [
        .target(name: "StorageFixCore", resources: [.process("Resources")]),
        .testTarget(name: "StorageFixCoreTests", dependencies: ["StorageFixCore"]),
    ]
)
