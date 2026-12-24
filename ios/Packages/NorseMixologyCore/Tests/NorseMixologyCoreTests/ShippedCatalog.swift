import Foundation
@testable import NorseMixologyCore

/// ios/NorseMixology/Resources — the files the app ships — not the test-target
/// copies, so a test reads what a release build would.
enum ShippedCatalog {
    static func resource(_ name: String) throws -> Data {
        let ios = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // NorseMixologyCoreTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // NorseMixologyCore
            .deletingLastPathComponent() // Packages
            .deletingLastPathComponent() // ios
        return try Data(contentsOf: ios.appending(path: "NorseMixology/Resources/\(name)"))
    }

    static func bundled() throws -> BundledCatalog {
        BundledCatalog(
            manifestData: try resource("manifest.json"),
            taxonomyData: try resource("taxonomy.json"),
            recipesData: try resource("recipes.json")
        )
    }
}
