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
            targets: ["sjeng"]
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
        .executableTarget(
            name: "sjeng",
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
            name: "CSjeng"
        ),
        // Runs the `sjeng` executable, which `swift test` builds, as a separate process.
        .testTarget(
            name: "sjengTests"
        )
    ],
    cLanguageStandard: .gnu89
)
