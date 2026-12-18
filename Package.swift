// swift-tools-version: 6.0

import PackageDescription

let ipScannerCoreTarget = Target.target(
    name: "IPScannerCore",
    path: "Sources/IPScannerCore"
)

let ipScannerCoreTestsTarget = Target.testTarget(
    name: "IPScannerCoreTests",
    dependencies: ["IPScannerCore"],
    path: "Tests/IPScannerCoreTests"
)

#if os(Linux)
let package = Package(
    name: "IPScanner",
    products: [
        .library(name: "IPScannerCore", targets: ["IPScannerCore"]),
    ],
    targets: [
        ipScannerCoreTarget,
        ipScannerCoreTestsTarget,
    ]
)
#else
let package = Package(
    name: "IPScanner",
    platforms: [
        .iOS(.v17),
        .macOS(.v14),
    ],
    products: [
        .library(name: "IPScanner", targets: ["IPScanner"]),
    ],
    targets: [
        ipScannerCoreTarget,
        .target(
            name: "IPScanner",
            dependencies: ["IPScannerCore"],
            path: "Sources/IPScanner",
            resources: [
                .process("Resources"),
            ]
        ),
        ipScannerCoreTestsTarget,
    ]
)
#endif