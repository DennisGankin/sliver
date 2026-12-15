// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Sliver",
    platforms: [.macOS(.v13)],
    targets: [
        .target(
            name: "CSensors",
            linkerSettings: [.linkedFramework("IOKit"), .linkedFramework("CoreFoundation")]
        ),
        .executableTarget(
            name: "Sliver",
            dependencies: ["CSensors"]
        ),
    ]
)
