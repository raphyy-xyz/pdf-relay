// swift-tools-version: 5.9
import PackageDescription

var targets: [Target] = [
    .target(name: "PDFRelayCore"),
    .testTarget(name: "PDFRelayCoreTests", dependencies: ["PDFRelayCore"])
]
var products: [Product] = [.library(name: "PDFRelayCore", targets: ["PDFRelayCore"])]
#if os(macOS)
targets.append(.executableTarget(name: "PDFRelay", dependencies: ["PDFRelayCore"]))
products.append(.executable(name: "PDFRelay", targets: ["PDFRelay"]))
#endif
let package = Package(name: "PDFRelay", platforms: [.macOS(.v13)],
                      products: products, targets: targets, swiftLanguageVersions: [.v5])
