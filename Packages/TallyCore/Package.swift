// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "TallyCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "TallyCore", targets: ["TallyCore"]),
    ],
    targets: [
        // Pure Swift domain logic: models, receipt extraction, spending queries.
        // No UI and no framework dependencies, so it is fast to test.
        .target(
            name: "TallyCore",
            swiftSettings: [.enableUpcomingFeature("BareSlashRegexLiterals")]
        ),
        .testTarget(name: "TallyCoreTests", dependencies: ["TallyCore"]),
    ]
)
