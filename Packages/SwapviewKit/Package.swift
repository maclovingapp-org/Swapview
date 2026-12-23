// swift-tools-version: 6.2
// Swapview's own code that doesn't need the running app: the domain logic (SwapviewCore) and the
// design system and views (SwapviewUI), so both can be unit tested and rendered offscreen.
import PackageDescription

let package = Package(
    name: "SwapviewKit",
    platforms: [.macOS(.v26)],
    products: [
        .library(name: "SwapviewCore", targets: ["SwapviewCore"]),
        .library(name: "SwapviewUI", targets: ["SwapviewUI"]),
    ],
    targets: [
        .target(name: "SwapviewCore"),
        .target(
            name: "SwapviewUI",
            dependencies: ["SwapviewCore"],
            resources: [.copy("Resources/Fonts")]
        ),
        .testTarget(name: "SwapviewCoreTests", dependencies: ["SwapviewCore"], resources: [.copy("Fixtures")]),
        .testTarget(name: "SwapviewUITests", dependencies: ["SwapviewUI", "SwapviewCore"]),
    ],
    swiftLanguageModes: [.v6]
)
