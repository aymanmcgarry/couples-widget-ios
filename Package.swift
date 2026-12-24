// swift-tools-version:6.0
// Only for testing the rules in Core/ without a Mac: `swift test`.
// The app itself is built from project.yml, which compiles the files in Core/ directly and leaves Later/ out.
import PackageDescription

let package = Package(
    name: "SillCore",
    targets: [
        .target(name: "SillCore", path: ".", sources: ["Core", "Later/Core"]),
        .testTarget(name: "CoreTests", dependencies: ["SillCore"], path: "Tests/CoreTests"),
    ],
    swiftLanguageModes: [.v5]
)
