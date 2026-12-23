import XCTest
@testable import NorseMixologyCore

/// The backup file also carries what lives in `UserDefaults`: the taste profile
/// and the pantry staples. Both are optional, so older files still open, and
/// both are checked like everything else read from a file.
final class BackupTasteProfileTests: XCTestCase {
    private static let answered = UserTasteProfile(sweetness: 0.85, bitterness: 0.15, citrus: 0.5, smokiness: 0.85,
                                                   herbal: 0.15, hasCompletedOnboarding: true)

    private var store: BackupTestStore!
    private var defaults: UserDefaults!
    private var suiteName: String!

    override func setUpWithError() throws {
        store = try BackupTestStore()
        // A suite named by a path keeps its file there, inside the store's folder. A plain
        // name would leave an empty plist in ~/Library/Preferences after every run.
        suiteName = try store.scratch().appendingPathComponent("suite").path
        defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
    }

    override func tearDown() {
        UserDefaults.standard.removePersistentDomain(forName: suiteName)
        defaults = nil
        store = nil
    }

    // MARK: - What counts as an answer

    func testHasRealAnswers() {
        XCTAssertFalse(UserTasteProfile().hasRealAnswers)
        XCTAssertFalse(UserTasteProfile(hasCompletedOnboarding: true).hasRealAnswers, "Skip leaves every axis neutral")
        XCTAssertFalse(UserTasteProfile(sweetness: 0.85, smokiness: 0.15).hasRealAnswers, "the quiz was not finished")
        XCTAssertTrue(UserTasteProfile(sweetness: 0.85, hasCompletedOnboarding: true).hasRealAnswers)
        XCTAssertTrue(UserTasteProfile(bitterness: 0.15, hasCompletedOnboarding: true).hasRealAnswers)
        XCTAssertTrue(UserTasteProfile(citrus: 0.85, hasCompletedOnboarding: true).hasRealAnswers)
        XCTAssertTrue(UserTasteProfile(smokiness: 0.15, hasCompletedOnboarding: true).hasRealAnswers)
        XCTAssertTrue(UserTasteProfile(herbal: 0.85, hasCompletedOnboarding: true).hasRealAnswers)
    }

    // MARK: - Export

    func testExportCarriesAProfileWithRealAnswers() throws {
        TasteProfileStore.save(Self.answered, defaults: defaults)

        let opened = try exportAndOpen()
        defer { opened.close() }

        XCTAssertEqual(opened.manifest.tasteProfile, Self.answered)
        XCTAssertTrue(opened.summary.hasTasteProfile)
        XCTAssertEqual(opened.manifest.formatVersion, 2, "additive fields do not change the format")
    }

    func testExportOmitsANeutralOrUnfinishedProfile() throws {
        let profiles: [UserTasteProfile?] = [nil, UserTasteProfile(hasCompletedOnboarding: true), UserTasteProfile(sweetness: 0.85)]
        for profile in profiles {
            if let profile { TasteProfileStore.save(profile, defaults: defaults) }

            let opened = try exportAndOpen()
            defer { opened.close() }

            XCTAssertNil(opened.manifest.tasteProfile, "\(String(describing: profile))")
            XCTAssertFalse(opened.summary.hasTasteProfile)
        }
    }

    func testExportCarriesThePantry() throws {
        PantryStore.save([.sugar, .eggs, .salt, .honey, .oranges], defaults: defaults)

        let opened = try exportAndOpen()
        defer { opened.close() }

        XCTAssertEqual(opened.manifest.pantry, ["eggs", "honey", "oranges", "salt", "sugar"])
        XCTAssertEqual(opened.summary.pantryStaples, 5)
    }

    func testExportOmitsAnEmptyPantry() throws {
        PantryStore.save([], defaults: defaults)

        let opened = try exportAndOpen()
        defer { opened.close() }

        XCTAssertNil(opened.manifest.pantry)
        XCTAssertEqual(opened.summary.pantryStaples, 0)
    }

    // MARK: - Reading

    func testAnOlderFileWithNoProfileStillOpens() throws {
        let fixture = try XCTUnwrap(Bundle.module.url(forResource: "backup-v1", withExtension: "nmbackup"))

        let opened = try BackupReader.open(fixture, temporaryDirectory: try store.scratch())
        defer { opened.close() }

        XCTAssertNil(opened.manifest.tasteProfile)
        XCTAssertNil(opened.manifest.pantry)
        XCTAssertFalse(opened.summary.hasTasteProfile)
        XCTAssertEqual(opened.summary.pantryStaples, 0)
    }

    /// The writer never puts such a profile in a file; a hand-made or edited one can.
    /// It counts as none, so a restore never sees it.
    func testANeutralOrUnfinishedProfileInAFileCountsAsNone() throws {
        let neutral = #""sweetness": 0.5, "bitterness": 0.5, "citrus": 0.5, "smokiness": 0.5, "herbal": 0.5"#
        let real = #""sweetness": 0.85, "bitterness": 0.15, "citrus": 0.5, "smokiness": 0.85, "herbal": 0.15"#
        for (axes, completed) in [(neutral, true), (neutral, false), (real, false)] {
            let profile = #""tasteProfile": {\#(axes), "hasCompletedOnboarding": \#(completed)}"#

            let opened = try open(extra: profile)
            defer { opened.close() }

            XCTAssertNil(opened.manifest.tasteProfile, profile)
            XCTAssertFalse(opened.summary.hasTasteProfile, profile)
        }
    }

    /// Dropping a profile without answers must not let a bad one through.
    func testAnOutOfRangeUnfinishedProfileIsStillRefused() {
        assertDamaged(extra: """
        "tasteProfile": {"sweetness": 1.5, "bitterness": 0.5, "citrus": 0.5, "smokiness": 0.5,
                         "herbal": 0.5, "hasCompletedOnboarding": false}
        """)
    }

    func testAnUnknownStapleIsNotCounted() throws {
        let opened = try open(extra: #""pantry": ["sugar", "unicorn"]"#)
        defer { opened.close() }

        XCTAssertEqual(opened.summary.pantryStaples, 1)
    }

    func testARepeatedStapleIsCountedOnce() throws {
        let opened = try open(extra: #""pantry": ["sugar", "sugar"]"#)
        defer { opened.close() }

        XCTAssertEqual(opened.summary.pantryStaples, 1)
    }

    func testAPantryThatIsNotAListOfStringsIsRefused() throws {
        for pantry in [#"[1, 2]"#, #""sugar""#] {
            assertDamaged(extra: #""pantry": \#(pantry)"#)
        }
    }

    func testAMalformedProfileIsRefusedAsDamaged() throws {
        // The same hand-made file opens when the values are good, so the refusals below are about the values.
        let good = try open(extra: Self.profileJSON(sweetness: "1"))
        XCTAssertEqual(good.manifest.tasteProfile?.sweetness, 1)
        good.close()

        assertDamaged(extra: Self.profileJSON(sweetness: "1.5"))
        assertDamaged(extra: Self.profileJSON(sweetness: #""high""#))
        assertDamaged(extra: Self.profileJSON(sweetness: "1e999"))
        assertDamaged(extra: #""tasteProfile": {"sweetness": 0.85}"#)
    }

    func testEveryProfileAxisMustBeBetweenZeroAndOne() throws {
        let axes: [WritableKeyPath<UserTasteProfile, Double>] = [\.sweetness, \.bitterness, \.citrus, \.smokiness, \.herbal]
        let folder = try store.scratch()
        for axis in axes {
            for value in [-0.1, 1.5, .nan, .infinity] {
                var profile = Self.answered
                profile[keyPath: axis] = value
                var manifest = BackupManifest(appVersion: "1.0", createdAt: BackupFixtures.date(0), tasteProfile: profile)
                XCTAssertThrowsError(try BackupReader.validate(&manifest, in: folder), "\(axis) = \(value)") { error in
                    XCTAssertEqual(error as? BackupError, .damaged)
                }
            }
            for value in [0.0, 1.0] {
                var profile = Self.answered
                profile[keyPath: axis] = value
                var manifest = BackupManifest(appVersion: "1.0", createdAt: BackupFixtures.date(0), tasteProfile: profile)
                XCTAssertNoThrow(try BackupReader.validate(&manifest, in: folder), "\(axis) = \(value)")
            }
        }
    }

    // MARK: - Helpers

    private func exportAndOpen() throws -> OpenedBackup {
        let archive = try BackupWriter.write(container: store.container, appVersion: "1.0",
                                             temporaryDirectory: try store.scratch(), defaults: defaults)
        return try BackupReader.open(archive, temporaryDirectory: try store.scratch())
    }

    /// Opens a hand-made file whose manifest has `extra` beside the usual keys.
    private func open(extra: String) throws -> OpenedBackup {
        let manifest = """
        {"formatVersion": 2, "appVersion": "1.0", "createdAt": "2026-10-18T12:00:00.000Z",
         "cabinet": [], "favourites": [], "shopping": [], "takes": [], "photos": [], \(extra)}
        """
        let archive = try BackupFixtures.archive(manifest: Data(manifest.utf8), in: try store.scratch())
        return try BackupReader.open(archive, temporaryDirectory: try store.scratch())
    }

    private func assertDamaged(extra: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertThrowsError(try open(extra: extra), extra, file: file, line: line) { error in
            XCTAssertEqual(error as? BackupError, .damaged, extra, file: file, line: line)
        }
    }

    private static func profileJSON(sweetness: String) -> String {
        """
        "tasteProfile": {"sweetness": \(sweetness), "bitterness": 0.15, "citrus": 0.5, "smokiness": 0.85,
                         "herbal": 0.15, "hasCompletedOnboarding": true}
        """
    }
}
