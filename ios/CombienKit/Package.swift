// swift-tools-version: 6.0
import PackageDescription

// Tout ce qui n'est pas de l'interface : modèles, lecture de stats.db, contenus
// partagés, formatage, règles de présentation, quiz. Testable avec `swift test`.
let package = Package(
  name: "CombienKit",
  platforms: [.iOS(.v17), .macOS(.v14)],
  products: [
    .library(name: "CombienKit", targets: ["CombienKit"]),
  ],
  targets: [
    .target(name: "CombienKit"),
    .testTarget(name: "CombienKitTests", dependencies: ["CombienKit"]),
  ],
  swiftLanguageModes: [.v5]
)
