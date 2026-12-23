import XCTest
@testable import NorseMixologyCore

/// Guards the catalog ids that user data points at (spec §5): favourites, ratings,
/// notes and photos hold recipe ids, cabinet and shopping rows hold style ids.
/// `Resources/catalog-ids.json` lists the ids the app has shipped.
/// `scripts/update-catalog-ids.py` (run by `make catalog`) adds new ones and never
/// removes or retires any. An id that is gone on purpose is put on `retired` by hand.
final class CatalogIdSnapshotTests: XCTestCase {
    private struct Snapshot: Decodable {
        struct Retired: Decodable {
            let id: UUID
            let reason: String
        }

        let recipes: [UUID]
        let styles: [UUID]
        let retired: [Retired]
    }

    func testEverySnapshotIdIsStillInTheShippedCatalog() throws {
        let snapshot = try snapshot()
        let retired = Set(snapshot.retired.map(\.id))
        let kinds = [
            ("recipe", snapshot.recipes, try shippedRecipeIds()),
            ("style", snapshot.styles, try shippedStyleIds()),
        ]
        for (kind, listed, shipped) in kinds {
            for id in listed where !shipped.contains(id) && !retired.contains(id) {
                XCTFail("""
                    \(kind) id \(id.uuidString.lowercased()) is no longer in the shipped catalog, so a restored \
                    phone would lose what points at it. If it was renamed, keep its old id in norse-catalog; \
                    if the removal is intended, add it to `retired` in Resources/catalog-ids.json by hand, with a \
                    reason. Do not delete it from `\(kind)s`: scripts/update-catalog-ids.py only adds ids, and \
                    never removes or retires one.
                    """)
            }
        }
    }

    func testEveryShippedIdIsInTheSnapshot() throws {
        let snapshot = try snapshot()
        let kinds = [
            ("recipe", Set(snapshot.recipes), try shippedRecipeIds()),
            ("style", Set(snapshot.styles), try shippedStyleIds()),
        ]
        for (kind, listed, shipped) in kinds {
            for id in shipped.subtracting(listed) {
                XCTFail("""
                    \(kind) id \(id.uuidString.lowercased()) is shipped but not listed in Resources/catalog-ids.json, \
                    so nothing would notice if it were dropped later. Run `python3 scripts/update-catalog-ids.py` \
                    from the repo root (`make catalog` does it for you) and commit the file.
                    """)
            }
        }
    }

    func testRetiredIdsAreReallyGone() throws {
        let shipped = try shippedRecipeIds().union(shippedStyleIds())
        for entry in try snapshot().retired where shipped.contains(entry.id) {
            XCTFail("""
                \(entry.id.uuidString.lowercased()) is on `retired` in Resources/catalog-ids.json \
                but is still in the shipped catalog; take it off `retired`.
                """)
        }
    }

    func testSnapshotIsSorted() throws {
        let snapshot = try snapshot()
        let lists = [
            ("recipes", snapshot.recipes),
            ("styles", snapshot.styles),
            ("retired", snapshot.retired.map(\.id)),
        ]
        for (name, ids) in lists {
            let listed = ids.map(\.uuidString)
            XCTAssertEqual(listed, listed.sorted(), "`\(name)` in Resources/catalog-ids.json is not sorted")
        }
    }

    private func snapshot() throws -> Snapshot {
        try JSONDecoder().decode(Snapshot.self, from: CatalogFixtures.resource("catalog-ids"))
    }

    private func shippedRecipeIds() throws -> Set<UUID> {
        let recipes = try JSONDecoder().decode([Recipe].self, from: ShippedCatalog.resource("recipes.json"))
        return Set(recipes.map(\.id))
    }

    private func shippedStyleIds() throws -> Set<UUID> {
        let categories = try JSONDecoder().decode(
            [IngredientCategory].self, from: ShippedCatalog.resource("taxonomy.json")
        )
        return Set(categories.flatMap(\.families).flatMap(\.styles).map(\.id))
    }
}
