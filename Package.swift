// swift-tools-version:6.0
// Only for testing the rules in Core/ without a Mac: `swift test`.
// The app itself is built from project.yml, which compiles the same files directly.
import PackageDescription

let package = Package(
    name: "SillCore",
    targets: [
        .target(name: "SillCore", path: "Core"),
        .testTarget(name: "CoreTests", dependencies: ["SillCore"], path: "Tests/CoreTests"),
    ],
    swiftLanguageModes: [.v5]
)
