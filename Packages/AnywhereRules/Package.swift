// swift-tools-version: 6.0

import PackageDescription

// Local replacement for the AnywhereRules package, whose upstream repository
// is not public. It ships the routing rules database (Rules.db) that
// AnywhereKit reads for the built-in service, ad-block and country rule sets.
let package = Package(
    name: "AnywhereRules",
    platforms: [.iOS(.v18), .macOS(.v15), .tvOS(.v18)],
    products: [
        .library(name: "AnywhereRules", targets: ["AnywhereRules"]),
    ],
    targets: [
        .target(
            name: "AnywhereRules",
            resources: [.copy("Resources/Rules.db")]
        ),
    ]
)
