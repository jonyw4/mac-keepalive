// swift-tools-version: 5.9
import PackageDescription
let package = Package(
    name: "MacKeepAlive",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "MacKeepAlive", targets: ["MacKeepAlive"])],
    targets: [
        .target(name: "KeepAliveCore"),
        .executableTarget(name: "MacKeepAlive", dependencies: ["KeepAliveCore"]),
        .testTarget(name: "KeepAliveCoreTests", dependencies: ["KeepAliveCore"])
    ]
)
