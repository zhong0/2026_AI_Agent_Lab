// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Janabi",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "Janabi",
            exclude: ["vocabulary.simplified.json"],
            resources: [.copy("vocabulary.json")]
        )
    ]
)
