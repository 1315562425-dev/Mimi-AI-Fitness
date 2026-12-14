// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "MimiFitnessCore",
    platforms: [.iOS(.v16), .macOS(.v13)],
    products: [
        .library(name: "MimiFitnessCore", targets: ["MimiFitnessCore"]),
    ],
    targets: [
        .target(
            name: "MimiFitnessCore",
            path: "Sources",
            exclude: [
                "UI",
                "AppState.swift",
                "ContentView.swift",
                "MimiAIFitnessApp.swift"
            ],
            sources: ["Core", "Database", "Services"],
            linkerSettings: [
                .linkedLibrary("sqlite3")
            ]
        ),
        .testTarget(
            name: "MimiCoreTests",
            dependencies: ["MimiFitnessCore"],
            path: "Tests/MimiCoreTests"
        ),
    ]
)
