import XCTest
@testable import NorseMixologyCore

/// Reads the files the app ships (`ShippedCatalog`), not the test-target copies,
/// so a bad sync can never reach a release build (row 17).
final class AppBundleCatalogTests: XCTestCase {
    func testShippedCatalogBootstrapsCleanly() throws {
        let paths = try CatalogFixtures.tempPaths()
        defer { try? FileManager.default.removeItem(at: paths.directory) }
        let bundled = try ShippedCatalog.bundled()
        guard case .loaded(let catalog) = CatalogBootstrap.run(paths: paths, bundled: bundled) else {
            return XCTFail("the shipped catalog does not bootstrap")
        }
        XCTAssertEqual(catalog.meta.source, .bundled)
        XCTAssertGreaterThanOrEqual(catalog.recipes.count, 150)
    }

    func testTestResourcesMatchTheShippedCatalog() throws {
        XCTAssertEqual(try CatalogFixtures.taxonomyData(), try ShippedCatalog.resource("taxonomy.json"))
        XCTAssertEqual(try CatalogFixtures.recipesData(), try ShippedCatalog.resource("recipes.json"))
    }
}
