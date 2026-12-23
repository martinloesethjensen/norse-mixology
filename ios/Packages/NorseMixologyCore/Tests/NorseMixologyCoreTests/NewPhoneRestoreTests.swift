import SwiftData
import XCTest
@testable import NorseMixologyCore

/// The user gets a new iPhone, restores it from the old one and expects
/// everything to be there. Each test builds the old phone's app folder, takes
/// the restore image of it, deletes the old phone and opens what arrived.
///
/// What SwiftData puts on disk, as seen on macOS 27.3 right after a save (iOS
/// was not checked):
/// - A large `.externalStorage` value is one file holding exactly its bytes, at
///   `.<store name without extension>_SUPPORT/_EXTERNAL_DATA/<UUID>` beside the
///   store: `.store_SUPPORT` here, `.default_SUPPORT` for the app's `default.store`.
///   If that file is missing, reading the value does not fail: it returns a few
///   dozen bytes of reference instead of the photo.
/// - No part of the store is flagged excluded from backup: not the store file,
///   `-wal`, `-shm`, the support folders or the external files. Only `Catalog`
///   and what is in it report the flag.
/// - A released container can leave SQLite open for a moment longer. While the
///   store is open the `-wal` file can be the only copy of the records, so a
///   backup without it can lose them.
final class NewPhoneRestoreTests: XCTestCase {
    private let fileManager = FileManager.default
    private var scratch: URL!
    private var suiteNames: [String] = []

    override func setUpWithError() throws {
        scratch = fileManager.temporaryDirectory
            .appendingPathComponent("NewPhoneRestoreTests-\(UUID().uuidString)", isDirectory: true)
        try fileManager.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        for name in suiteNames { UserDefaults.standard.removePersistentDomain(forName: name) }
        suiteNames = []
        try? fileManager.removeItem(at: scratch)
    }

    // MARK: - Tests

    /// Without this, the photos could sit inside the store file and the tests
    /// below would say nothing about the files SwiftData keeps beside it.
    /// Every test checks it on both phones; this one is named for it.
    func testFixtureReallyUsesExternalStorage() throws {
        try assertPhotosAreStoredExternally(in: try makeLiveFolder())
    }

    func testEveryRecordComesBackWithTheSameValues() throws {
        let phone = try restoreOnNewPhone(try makeLiveFolder())

        try withStore(at: phone.storeURL) { context in
            let cabinet = try context.fetch(FetchDescriptor<CabinetItem>(sortBy: [SortDescriptor(\.displayName)]))
            XCTAssertEqual(cabinet.count, 2)
            guard cabinet.count == 2 else { return }
            assertEqual(cabinet[0], Fixture.gin())
            assertEqual(cabinet[1], Fixture.vermouth())

            let favourites = try context.fetch(FetchDescriptor<FavouriteRecipe>(sortBy: [SortDescriptor(\.dateFavourited)]))
            XCTAssertEqual(favourites.count, 2)
            guard favourites.count == 2 else { return }
            XCTAssertEqual(favourites.map(\.id), [Fixture.favouriteId, Fixture.secondFavouriteId])
            XCTAssertEqual(favourites.map(\.recipeId), [Fixture.negroni, Fixture.manhattan])
            XCTAssertEqual(favourites.map(\.recipeName), ["Negroni", "Manhattan"])
            XCTAssertEqual(favourites.map(\.dateFavourited), [Fixture.date(10), Fixture.date(11)])

            let shopping = try context.fetch(FetchDescriptor<ShoppingItem>(sortBy: [SortDescriptor(\.dateAdded)]))
            XCTAssertEqual(shopping.count, 2)
            guard shopping.count == 2 else { return }
            XCTAssertEqual(shopping.map(\.id), [Fixture.shoppingId, Fixture.secondShoppingId])
            XCTAssertEqual(shopping.map(\.ingredientStyleId), [Fixture.sweetVermouth, Fixture.dryVermouth])
            XCTAssertEqual(shopping.map(\.styleName), ["Sweet/Rosso Vermouth", "Dry Vermouth"])
            XCTAssertEqual(shopping.map(\.dateAdded), [Fixture.date(20), Fixture.date(21)])

            let takes = try context.fetch(FetchDescriptor<RecipeTake>(sortBy: [SortDescriptor(\.updatedAt)]))
            XCTAssertEqual(takes.count, 2)
            guard takes.count == 2 else { return }
            XCTAssertEqual(takes.map(\.id), [Fixture.takeId, Fixture.secondTakeId])
            XCTAssertEqual(takes.map(\.recipeId), [Fixture.daiquiri, Fixture.mojito])
            XCTAssertEqual(takes.map(\.recipeName), ["Daiquiri", "Mojito"])
            XCTAssertEqual(takes.map(\.rating), [3.5, 0.5])
            XCTAssertEqual(takes.map(\.notes), [Fixture.notes, Fixture.secondNotes])
            XCTAssertEqual(takes.map(\.updatedAt), [Fixture.date(30), Fixture.date(31)])

            let photos = try context.fetch(FetchDescriptor<RecipePhoto>(sortBy: [SortDescriptor(\.dateAdded)]))
            XCTAssertEqual(photos.map(\.id), Fixture.photos.map(\.id))
            XCTAssertEqual(photos.map(\.recipeId), Fixture.photos.map(\.recipeId))
            XCTAssertEqual(photos.map(\.dateAdded), Fixture.photos.map(\.dateAdded))
        }
    }

    /// Each photo is compared with its own record's bytes, so two swapped photos fail.
    func testPhotoBytesSurviveExactly() throws {
        let phone = try restoreOnNewPhone(try makeLiveFolder())

        try withStore(at: phone.storeURL) { context in
            let photos = try context.fetch(FetchDescriptor<RecipePhoto>())
            XCTAssertEqual(photos.count, Fixture.photos.count)
            for expected in Fixture.photos {
                let photo = try XCTUnwrap(photos.first { $0.id == expected.id })
                var full = photo.full
                // Opening a store right after releasing one can make CoreData return a short reference although the
                // file is intact (about 0.2% of reopens). Read once more, keeping this container open.
                if full != expected.full, try hasIntactPhotoFile(phone, of: expected) {
                    try withStore(at: phone.storeURL) { fresh in
                        let again = try fresh.fetch(FetchDescriptor<RecipePhoto>()).first { $0.id == expected.id }
                        full = try XCTUnwrap(again).full
                    }
                }
                // Compared as a flag so a failure does not print 400 KB.
                XCTAssertTrue(full == expected.full, "full photo differs: \(full.count) bytes")
                XCTAssertTrue(photo.thumbnail == expected.thumbnail, "thumbnail differs: \(photo.thumbnail.count) bytes")
            }
        }
    }

    func testTheCatalogFolderIsNotInTheRestoreImage() throws {
        let live = try makeLiveFolder()
        XCTAssertTrue(fileManager.fileExists(atPath: live.catalogPaths.live.path), "there is no catalog to leave behind")

        let phone = try restoreOnNewPhone(live)

        XCTAssertFalse(fileManager.fileExists(atPath: phone.catalogPaths.directory.path))
        // Its neighbour did arrive, so the folder above it was copied.
        XCTAssertTrue(fileManager.fileExists(atPath: phone.storeURL.path))
    }

    func testCatalogRebuildsOfflineFromTheShippedBundle() throws {
        // The old phone runs a newer, downloaded catalog: had it travelled, the source would be `.remote`.
        let phone = try restoreOnNewPhone(try makeLiveFolder())

        let catalog = try bootstrapCatalog(phone)

        XCTAssertEqual(catalog.meta.source, .bundled)
        XCTAssertGreaterThanOrEqual(catalog.recipes.count, 150)
    }

    func testRestoredRecordsStillPointAtRealRecipesAndStyles() throws {
        let phone = try restoreOnNewPhone(try makeLiveFolder())
        let catalog = try bootstrapCatalog(phone)
        let recipeIds = Set(catalog.recipes.map(\.id))
        let styles = TaxonomyIndex(categories: catalog.categories).stylesById

        try withStore(at: phone.storeURL) { context in
            let pointedAtRecipes = try context.fetch(FetchDescriptor<FavouriteRecipe>()).map(\.recipeId)
                + context.fetch(FetchDescriptor<RecipeTake>()).map(\.recipeId)
                + context.fetch(FetchDescriptor<RecipePhoto>()).map(\.recipeId)
            let pointedAtStyles = try context.fetch(FetchDescriptor<CabinetItem>()).map(\.ingredientStyleId)
                + context.fetch(FetchDescriptor<ShoppingItem>()).map(\.ingredientStyleId)
            XCTAssertEqual(pointedAtRecipes.count, 6)
            XCTAssertEqual(pointedAtStyles.count, 4)

            for id in pointedAtRecipes { XCTAssertTrue(recipeIds.contains(id), "no recipe \(id)") }
            for id in pointedAtStyles { XCTAssertNotNil(styles[id], "no ingredient style \(id)") }
        }
    }

    func testPreferencesSurviveTheCopy() throws {
        let phone = try restoreOnNewPhone(try makeLiveFolder())

        // The copied plist, loaded into a suite that has never held anything.
        let plist = try Data(contentsOf: phone.preferencesPlist)
        let domain = try XCTUnwrap(PropertyListSerialization.propertyList(from: plist, format: nil) as? [String: Any])
        let (defaults, name) = try makeSuite()
        XCTAssertEqual(TasteProfileStore.load(defaults: defaults), .neutral)
        XCTAssertEqual(PantryStore.load(defaults: defaults), [])
        defaults.setPersistentDomain(domain, forName: name)

        XCTAssertEqual(TasteProfileStore.load(defaults: defaults), Fixture.tasteProfile)
        XCTAssertEqual(PantryStore.load(defaults: defaults), Fixture.pantry)
    }

    // MARK: - The launch check

    func testAFlaggedExternalStorageFolderIsPutBackIntoBackups() throws {
        let live = try makeLiveFolder()
        let externalFile = try XCTUnwrap(try files(under: live.supportFolder).first)
        // The folder between them too: a flag on any level keeps the file out.
        try BackupFlag.exclude(live.supportFolder)
        try BackupFlag.exclude(externalFile.deletingLastPathComponent())
        try BackupFlag.exclude(externalFile)

        XCTAssertTrue(StoreBackupCheck.ensureIncluded(live.storeURL))
        // Reads as flagged while any folder above it is.
        XCTAssertFalse(try BackupFlag.isExcluded(externalFile))

        let image = scratch.appendingPathComponent("image", isDirectory: true)
        try RestoreImage.make(from: live.root, to: image)
        let path = "Library/Application Support/.store_SUPPORT/_EXTERNAL_DATA/\(externalFile.lastPathComponent)"
        XCTAssertTrue(fileManager.fileExists(atPath: image.appendingPathComponent(path).path), "the photo is left behind")
        XCTAssertFalse(StoreBackupCheck.ensureIncluded(live.storeURL), "nothing to fix the second time")
    }

    func testAFlaggedStoreAndSidecarsArePutBackIntoBackups() throws {
        let live = try makeLiveFolder()
        let names = ["store.sqlite", "store.sqlite-wal", "store.sqlite-shm"]
        // Read the flag first, as a caller might have: `URL` remembers the answer.
        let storeURL = live.storeURL
        XCTAssertEqual(try storeURL.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup, false)
        for name in names {
            let url = live.applicationSupport.appendingPathComponent(name)
            if !fileManager.fileExists(atPath: url.path) { try Data().write(to: url) }
            try BackupFlag.exclude(url)
        }

        XCTAssertTrue(StoreBackupCheck.ensureIncluded(storeURL))

        for name in names {
            XCTAssertFalse(try BackupFlag.isExcluded(live.applicationSupport.appendingPathComponent(name)), name)
        }
    }

    func testNothingInTheLiveStoreIsFlaggedAfterNormalUse() throws {
        let live = try makeLiveFolder()

        // The catalog folder is the one thing beside the store that is meant to be flagged.
        let flagged = try fileManager.subpathsOfDirectory(atPath: live.applicationSupport.path)
            .filter { $0 != "Catalog" && !$0.hasPrefix("Catalog/") }
            .filter { try BackupFlag.isExcluded(live.applicationSupport.appendingPathComponent($0)) }

        XCTAssertEqual(flagged, [])
    }

    // MARK: - The old phone and the new one

    /// An app container as it looks on a phone: the SwiftData store, the catalog
    /// folder beside it and the preferences plist.
    private struct LiveFolder {
        let root: URL
        let preferencesSuiteName: String

        var applicationSupport: URL { root.appendingPathComponent("Library/Application Support", isDirectory: true) }
        var storeURL: URL { applicationSupport.appendingPathComponent("store.sqlite") }
        /// Where SwiftData keeps `.externalStorage` values for `store.sqlite`.
        var supportFolder: URL { applicationSupport.appendingPathComponent(".store_SUPPORT", isDirectory: true) }
        var catalogPaths: CatalogPaths { CatalogPaths(directory: applicationSupport.appending(path: "Catalog", directoryHint: .isDirectory)) }
        var preferencesPlist: URL { root.appendingPathComponent("Library/Preferences/app.plist") }
    }

    private func makeLiveFolder() throws -> LiveFolder {
        let (defaults, suiteName) = try makeSuite()
        let live = LiveFolder(root: scratch.appendingPathComponent("old-phone", isDirectory: true),
                              preferencesSuiteName: suiteName)
        try fileManager.createDirectory(at: live.applicationSupport, withIntermediateDirectories: true)

        // The restore image copies the store's files one by one, so SQLite must
        // have closed them first: a checkpoint in between would look like lost
        // data. A released container does not guarantee that, hence two waits.
        // `-wal` and `-shm` are still copied if present: a real backup can catch
        // an open store.
        weak var releasedContainer: ModelContainer?
        try withStore(at: live.storeURL) { context in
            releasedContainer = context.container
            context.insert(Fixture.gin())
            context.insert(Fixture.vermouth())
            context.insert(FavouriteRecipe(id: Fixture.favouriteId, recipeId: Fixture.negroni, recipeName: "Negroni",
                                           dateFavourited: Fixture.date(10)))
            context.insert(FavouriteRecipe(id: Fixture.secondFavouriteId, recipeId: Fixture.manhattan, recipeName: "Manhattan",
                                           dateFavourited: Fixture.date(11)))
            context.insert(ShoppingItem(id: Fixture.shoppingId, ingredientStyleId: Fixture.sweetVermouth,
                                        styleName: "Sweet/Rosso Vermouth", dateAdded: Fixture.date(20)))
            context.insert(ShoppingItem(id: Fixture.secondShoppingId, ingredientStyleId: Fixture.dryVermouth,
                                        styleName: "Dry Vermouth", dateAdded: Fixture.date(21)))
            context.insert(RecipeTake(id: Fixture.takeId, recipeId: Fixture.daiquiri, recipeName: "Daiquiri", rating: 3.5,
                                      notes: Fixture.notes, updatedAt: Fixture.date(30)))
            context.insert(RecipeTake(id: Fixture.secondTakeId, recipeId: Fixture.mojito, recipeName: "Mojito", rating: 0.5,
                                      notes: Fixture.secondNotes, updatedAt: Fixture.date(31)))
            for photo in Fixture.photos {
                context.insert(RecipePhoto(id: photo.id, recipeId: photo.recipeId, thumbnail: photo.thumbnail,
                                           full: photo.full, dateAdded: photo.dateAdded))
            }
            try context.save()
            XCTAssertFalse(openFiles(under: live.root).isEmpty, "the scan does not see the open store")
        }
        // SwiftData can hold the container for a moment past its scope.
        wait { releasedContainer == nil }
        XCTAssertNil(releasedContainer, "the live container is still alive")

        // A catalog downloaded after the app was built, newer than the bundled one.
        try live.catalogPaths.prepareDirectory()
        try CatalogFixtures.installLive(at: live.catalogPaths, generatedAt: Date(timeIntervalSince1970: 4_000_000_000),
                                        source: .remote)

        TasteProfileStore.save(Fixture.tasteProfile, defaults: defaults)
        PantryStore.save(Fixture.pantry, defaults: defaults)
        let domain = try XCTUnwrap(defaults.persistentDomain(forName: suiteName))
        try fileManager.createDirectory(at: live.preferencesPlist.deletingLastPathComponent(), withIntermediateDirectories: true)
        try PropertyListSerialization.data(fromPropertyList: domain, format: .binary, options: 0)
            .write(to: live.preferencesPlist)

        wait { openFiles(under: live.root).isEmpty }
        XCTAssertEqual(openFiles(under: live.root), [], "files of the old phone are still open")
        try assertPhotosAreStoredExternally(in: live)
        return live
    }

    /// Copies what a backup would into a new root, then loses the old phone, so
    /// nothing can be read from it by accident.
    private func restoreOnNewPhone(_ live: LiveFolder) throws -> LiveFolder {
        let phone = LiveFolder(root: scratch.appendingPathComponent("new-phone", isDirectory: true),
                               preferencesSuiteName: live.preferencesSuiteName)
        try RestoreImage.make(from: live.root, to: phone.root)
        try fileManager.removeItem(at: live.root)
        UserDefaults.standard.removePersistentDomain(forName: live.preferencesSuiteName)
        // Opening a missing store would quietly create an empty one.
        XCTAssertTrue(fileManager.fileExists(atPath: phone.storeURL.path), "the store did not arrive")
        try assertPhotosAreStoredExternally(in: phone)
        return phone
    }

    /// Opens the store, runs `body` and releases the container again.
    private func withStore(at url: URL, _ body: (ModelContext) throws -> Void) throws {
        try autoreleasepool {
            let configuration = ModelConfiguration(schema: AppSchema.schema, url: url)
            let container = try ModelContainer(for: AppSchema.schema, configurations: [configuration])
            try withExtendedLifetime(container) { try body(ModelContext(container)) }
        }
    }

    private func bootstrapCatalog(_ phone: LiveFolder) throws -> LoadedCatalog {
        let result = CatalogBootstrap.run(paths: phone.catalogPaths, bundled: try ShippedCatalog.bundled())
        guard case .loaded(let catalog) = result else {
            XCTFail("no catalog on the new phone: \(result)")
            throw CatalogError.missingDatabase
        }
        return catalog
    }

    /// A suite named by a path keeps its file there. A plain name would leave an
    /// empty plist in ~/Library/Preferences after every run.
    private func makeSuite() throws -> (UserDefaults, String) {
        let name = scratch.appendingPathComponent("suite-\(UUID().uuidString)").path
        suiteNames.append(name)
        return (try XCTUnwrap(UserDefaults(suiteName: name)), name)
    }

    /// Spins the run loop until `condition` holds, for at most five seconds.
    private func wait(until condition: () -> Bool) {
        let deadline = Date().addingTimeInterval(5)
        while !condition(), Date() < deadline {
            RunLoop.current.run(until: Date().addingTimeInterval(0.01))
        }
    }

    /// The files below `folder` that this process holds a descriptor for.
    private func openFiles(under folder: URL) -> [String] {
        (0 ..< getdtablesize()).compactMap { descriptor in
            var buffer = [CChar](repeating: 0, count: Int(MAXPATHLEN))
            guard fcntl(descriptor, F_GETPATH, &buffer) != -1 else { return nil }
            let path = buffer.withUnsafeBufferPointer { String(cString: $0.baseAddress!) }
            // Contains, not starts with: the kernel says `/private/var/…` for `/var/…`.
            return path.contains(folder.path + "/") ? path : nil
        }
    }

    private func assertPhotosAreStoredExternally(in phone: LiveFolder, file: StaticString = #filePath,
                                               line: UInt = #line) throws {
        for photo in Fixture.photos {
            let sizes = try files(under: phone.supportFolder).map { try Data(contentsOf: $0).count }
            XCTAssertTrue(try hasIntactPhotoFile(phone, of: photo),
                          "no external file holds the \(photo.full.count) byte photo; sizes found: \(sizes)",
                          file: file, line: line)
        }
    }

    /// Whether an external file holds exactly the photo's bytes.
    private func hasIntactPhotoFile(_ phone: LiveFolder, of photo: Fixture.Photo) throws -> Bool {
        try files(under: phone.supportFolder).contains { try Data(contentsOf: $0) == photo.full }
    }

    /// Every file below `folder`, hidden ones included.
    private func files(under folder: URL) throws -> [URL] {
        let enumerator = try XCTUnwrap(fileManager.enumerator(at: folder, includingPropertiesForKeys: [.isRegularFileKey]))
        return try enumerator.compactMap { $0 as? URL }
            .filter { try $0.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true }
    }

    private func assertEqual(_ actual: CabinetItem, _ expected: CabinetItem, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(actual.id, expected.id, file: file, line: line)
        XCTAssertEqual(actual.ingredientStyleId, expected.ingredientStyleId, file: file, line: line)
        XCTAssertEqual(actual.ingredientFamilyId, expected.ingredientFamilyId, file: file, line: line)
        XCTAssertEqual(actual.categoryId, expected.categoryId, file: file, line: line)
        XCTAssertEqual(actual.displayName, expected.displayName, file: file, line: line)
        XCTAssertEqual(actual.brand, expected.brand, file: file, line: line)
        XCTAssertEqual(actual.style, expected.style, file: file, line: line)
        XCTAssertEqual(actual.family, expected.family, file: file, line: line)
        XCTAssertEqual(actual.category, expected.category, file: file, line: line)
        XCTAssertEqual(actual.flavorProfile, expected.flavorProfile, file: file, line: line)
        XCTAssertEqual(actual.dateAdded, expected.dateAdded, file: file, line: line)
        XCTAssertEqual(actual.isRunningLow, expected.isRunningLow, file: file, line: line)
    }
}

/// What the user had on the old phone. Recipe and style ids are from the shipped
/// catalog; no value equals a model's default, so a lost one shows.
private enum Fixture {
    static let negroni = UUID(uuidString: "fe8bd144-ecb0-5555-bdc1-45c274d27455")!
    static let daiquiri = UUID(uuidString: "ac438618-faa6-5d7f-b4c6-e95d805b859d")!
    static let margarita = UUID(uuidString: "9e09ff13-e0a0-5c9f-9b78-6d4ffcc24720")!
    static let manhattan = UUID(uuidString: "dc592efc-c6ab-5337-be18-e9a23e5c502d")!
    static let mojito = UUID(uuidString: "d99a7228-c9f5-57c5-a6fe-3b3d9ab8f1e4")!
    static let londonDryGin = UUID(uuidString: "b70a6068-f6c9-5209-b599-dd300cafcb1e")!
    static let sweetVermouth = UUID(uuidString: "ba07b5f0-9235-54b7-83e3-e9c49b7adce2")!

    static let dryVermouth = UUID(uuidString: "57c32c4b-98c0-50da-bfa0-48ac54bc0f92")!

    static let favouriteId = UUID()
    static let secondFavouriteId = UUID()
    static let shoppingId = UUID()
    static let secondShoppingId = UUID()
    static let takeId = UUID()
    static let secondTakeId = UUID()
    private static let ginId = UUID()
    private static let vermouthId = UUID()

    static let notes = "Crème de cassis à côté — señor’s favourite 🍸🇳🇴\nSecond line."
    static let secondNotes = "Trop sucré — less sugar next time 🌿"

    struct Photo {
        let id = UUID()
        let recipeId: UUID
        let full: Data
        let thumbnail: Data
        let dateAdded: Date
    }

    /// Oldest first. Hundreds of KB that neither repeat nor compress, far past what SwiftData keeps inside the store.
    static let photos = [
        Photo(recipeId: margarita, full: randomBytes(400_000), thumbnail: randomBytes(2_000), dateAdded: date(40)),
        Photo(recipeId: mojito, full: randomBytes(300_000), thumbnail: randomBytes(1_500), dateAdded: date(41)),
    ]

    static let tasteProfile = UserTasteProfile(sweetness: 0.85, bitterness: 0.15, citrus: 0.5, smokiness: 0.85,
                                               herbal: 0.15, hasCompletedOnboarding: true)
    static let pantry: Set<PantryStaple> = [.sugar, .lemonsAndLimes]

    /// Whole seconds in the past, never "now".
    static func date(_ seconds: TimeInterval) -> Date { Date(timeIntervalSince1970: 1_760_000_000 + seconds) }

    static func gin() -> CabinetItem {
        CabinetItem(
            id: ginId, ingredientStyleId: londonDryGin,
            ingredientFamilyId: UUID(uuidString: "571a5792-21c0-53b2-b64a-50726c22c176")!,
            categoryId: UUID(uuidString: "1e7badd7-aaab-58b9-8976-79ec778da5cf")!,
            displayName: "Gin from the airport", brand: "Tanqueray", style: "London Dry Gin", family: "Gin",
            category: "Spirit",
            flavorProfile: FlavorProfile(sweetness: 0.11, bitterness: 0.22, smokiness: 0.33, citrus: 0.44, floral: 0.55,
                                         spice: 0.66, herbal: 0.77, fruity: 0.88, oaky: 0.99, abv: 42.25),
            dateAdded: date(1), isRunningLow: false)
    }

    static func vermouth() -> CabinetItem {
        CabinetItem(
            id: vermouthId, ingredientStyleId: sweetVermouth,
            ingredientFamilyId: UUID(uuidString: "d9cccfea-29d8-5028-8260-433915e77316")!,
            categoryId: UUID(uuidString: "15db1e62-658f-5c37-8ddc-6f92918da512")!,
            displayName: "Vermouth rosso", brand: nil, style: "Sweet/Rosso Vermouth", family: "Vermouth",
            category: "Wine & Fortified",
            flavorProfile: FlavorProfile(sweetness: 0.6, bitterness: 0.3, smokiness: 0.05, citrus: 0.15, floral: 0.25,
                                         spice: 0.45, herbal: 0.65, fruity: 0.35, oaky: 0.12, abv: 16),
            dateAdded: date(2), isRunningLow: true)
    }

    private static func randomBytes(_ count: Int) -> Data {
        Data((0 ..< count).map { _ in UInt8.random(in: .min ... .max) })
    }
}
