import XCTest
@testable import NorseMixologyCore

/// Guards the catalog ids that user data points at (spec §5): favourites, ratings,
/// notes and photos hold recipe ids; cabinet and shopping rows hold style ids; cabinet
/// rows also hold family and category ids, and matching groups them by the stored family
/// id, so a changed one silently stops same-family substitutes.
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
        let families: [UUID]
        let categories: [UUID]
        let retired: [Retired]
    }

    /// One id list in the snapshot, next to what the app ships.
    private struct IDList {
        let name: String
        let kind: String
        let listed: [UUID]
        let shipped: Set<UUID>
    }

    func testEverySnapshotIdIsStillInTheShippedCatalog() throws {
        let snapshot = try snapshot()
        let retired = Set(snapshot.retired.map(\.id))
        for list in try idLists(snapshot) {
            for id in list.listed where !list.shipped.contains(id) && !retired.contains(id) {
                XCTFail("""
                    \(list.kind) id \(id.uuidString.lowercased()) is no longer in the shipped catalog, so a restored \
                    phone would lose what points at it. If it was renamed, keep its old id in norse-catalog; \
                    if the removal is intended, add it to `retired` in Resources/catalog-ids.json by hand, with a \
                    reason. Do not delete it from `\(list.name)`: scripts/update-catalog-ids.py only adds ids, and \
                    never removes or retires one.
                    """)
            }
        }
    }

    func testEveryShippedIdIsInTheSnapshot() throws {
        for list in try idLists(snapshot()) {
            for id in list.shipped.subtracting(list.listed) {
                XCTFail("""
                    \(list.kind) id \(id.uuidString.lowercased()) is shipped but not listed in `\(list.name)` in \
                    Resources/catalog-ids.json, so nothing would notice if it were dropped later. Run \
                    `python3 scripts/update-catalog-ids.py` from the repo root (`make catalog` does it for you) \
                    and commit the file.
                    """)
            }
        }
    }

    func testRetiredIdsAreReallyGone() throws {
        let snapshot = try snapshot()
        let shipped = try idLists(snapshot).reduce(into: Set<UUID>()) { $0.formUnion($1.shipped) }
        for entry in snapshot.retired where shipped.contains(entry.id) {
            XCTFail("""
                \(entry.id.uuidString.lowercased()) is on `retired` in Resources/catalog-ids.json \
                but is still in the shipped catalog; take it off `retired`.
                """)
        }
    }

    func testSnapshotIsSorted() throws {
        let snapshot = try snapshot()
        let lists = try idLists(snapshot).map { ($0.name, $0.listed) }
            + [("retired", snapshot.retired.map(\.id))]
        for (name, ids) in lists {
            let listed = ids.map(\.uuidString)
            XCTAssertEqual(listed, listed.sorted(), "`\(name)` in Resources/catalog-ids.json is not sorted")
        }
    }

    private func snapshot() throws -> Snapshot {
        try JSONDecoder().decode(Snapshot.self, from: CatalogFixtures.resource("catalog-ids"))
    }

    private func idLists(_ snapshot: Snapshot) throws -> [IDList] {
        let recipes = try JSONDecoder().decode([Recipe].self, from: ShippedCatalog.resource("recipes.json"))
        let categories = try JSONDecoder().decode(
            [IngredientCategory].self, from: ShippedCatalog.resource("taxonomy.json")
        )
        let families = categories.flatMap(\.families)
        return [
            IDList(name: "recipes", kind: "recipe", listed: snapshot.recipes, shipped: Set(recipes.map(\.id))),
            IDList(name: "styles", kind: "style", listed: snapshot.styles,
                   shipped: Set(families.flatMap(\.styles).map(\.id))),
            IDList(name: "families", kind: "family", listed: snapshot.families, shipped: Set(families.map(\.id))),
            IDList(name: "categories", kind: "category", listed: snapshot.categories,
                   shipped: Set(categories.map(\.id))),
        ]
    }
}
