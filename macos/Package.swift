// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "eSLIFY",
    platforms: [.macOS(.v15)],
    targets: [
        // zlib du système (libz) : enregistrements compressés des plugins
        .systemLibrary(name: "CZlib"),
        // Lecture, éligibilité, compactage des FormID, pex et historique, sans interface (testable seul)
        .target(name: "EslCore", dependencies: ["CZlib"]),
        .executableTarget(name: "eSLIFY", dependencies: ["EslCore"]),
        .testTarget(name: "EslCoreTests", dependencies: ["EslCore"]),
    ],
    swiftLanguageModes: [.v5]
)
