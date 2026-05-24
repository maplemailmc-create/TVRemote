// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "TVRemote",
    platforms: [.iOS(.v17)],
    products: [
        .executable(name: "TVRemote", targets: ["TVRemote"])
    ],
    targets: [
        .executableTarget(name: "TVRemote", path: "Sources/TVRemote")
    ]
)
