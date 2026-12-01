// swift-tools-version:5.9
import PackageDescription

#if os(Linux)
let libraryType: PackageDescription.Product.Library.LibraryType = .dynamic
#else
let libraryType: PackageDescription.Product.Library.LibraryType = .static
#endif

let package = Package(
    name: "sjeng",
    products: [
        .executable(
            name: "sjeng",
            targets: ["SjengCommand"]
        ),
        .library(
            name: "Chess",
            type: libraryType,
            targets: ["Chess"]
        )
    ],
    dependencies: [
        // GDBM
    ],
    targets: [
        // Not named "sjeng": SwiftPM renames a testable executable's entry point to
        // "<target>_main", which would collide with the engine's own sjeng_main.
        .executableTarget(
            name: "SjengCommand",
            dependencies: [
                "CSjeng"
            ]
        ),
        .target(
            name: "Chess",
            dependencies: [
                "CSjeng"
            ]
        ),
        .target(
            name: "CSjeng",
            linkerSettings: [
                // floorf and friends live in libm, which Linux doesn't link by default.
                .linkedLibrary("m", .when(platforms: [.linux]))
            ]
        ),
        // Runs the `sjeng` executable, which `swift test` builds, as a separate process.
        .testTarget(
            name: "sjengTests"
        )
    ],
    cLanguageStandard: .gnu89
)
