import SwiftData
import XCTest
@testable import NorseMixologyCore

/// The backup file also carries what lives in `UserDefaults`: the taste profile
/// and the pantry staples. Both are optional, so older files still open, and
/// both are checked like everything else read from a file.
final class BackupTasteProfileTests: XCTestCase {
    private static let answered = UserTasteProfile(sweetness: 0.85, bitterness: 0.15, citrus: 0.5, smokiness: 0.85,
                                                   herbal: 0.15, hasCompletedOnboarding: true)

    private var store: BackupTestStore!
    private var defaults: UserDefaults { store.defaults }

    override func setUpWithError() throws {
        store = try BackupTestStore()
    }

    override func tearDown() {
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

    // MARK: - Restoring the profile

    func testAProfileIsAppliedToAPhoneWithNone() throws {
        let backup = try opened(profile: Self.answered)
        defer { backup.close() }

        let result = try restore(backup)

        XCTAssertTrue(result.tasteProfileRestored)
        XCTAssertFalse(result.isEmpty)
        XCTAssertEqual(TasteProfileStore.load(defaults: defaults), Self.answered)
    }

    func testANeutralCompletedProfileIsReplaced() throws {
        TasteProfileStore.save(UserTasteProfile(hasCompletedOnboarding: true), defaults: defaults)
        let backup = try opened(profile: Self.answered)
        defer { backup.close() }

        XCTAssertTrue(try restore(backup).tasteProfileRestored)
        XCTAssertEqual(TasteProfileStore.load(defaults: defaults), Self.answered)
    }

    func testRealAnswersOnThePhoneAreNeverOverwritten() throws {
        TasteProfileStore.save(Self.newerAnswers, defaults: defaults)
        let backup = try opened(profile: Self.answered)
        defer { backup.close() }

        let result = try restore(backup)

        XCTAssertFalse(result.tasteProfileRestored)
        XCTAssertTrue(result.isEmpty)
        XCTAssertEqual(TasteProfileStore.load(defaults: defaults), Self.newerAnswers)
    }

    func testRestoringTwiceAfterTheUserAnsweredKeepsTheNewAnswers() throws {
        let backup = try opened(profile: Self.answered)
        defer { backup.close() }
        XCTAssertTrue(try restore(backup).tasteProfileRestored)
        TasteProfileStore.save(Self.newerAnswers, defaults: defaults)

        let second = try restore(backup)

        XCTAssertTrue(second.isEmpty)
        XCTAssertEqual(TasteProfileStore.load(defaults: defaults), Self.newerAnswers)
    }

    /// The store has nothing to add, which must not end the restore early.
    func testAProfileOnlyBackupStillApplies() throws {
        let backup = try opened(profile: Self.answered)
        defer { backup.close() }

        let result = try restore(backup)

        XCTAssertTrue(result.tasteProfileRestored)
        XCTAssertFalse(result.isEmpty, "not \"Already up to date\"")
        XCTAssertEqual(result.cabinetAdded, 0)
    }

    /// Preferences cannot be rolled back, so they are written only once the store is safe.
    func testPreferencesAreWrittenOnlyAfterTheStoreIsSaved() throws {
        let backup = try opened(profile: Self.answered, pantry: ["sugar"], cabinet: [Self.campari])
        defer { backup.close() }
        var saves = 0

        let result = try BackupMerger.merge(backup, into: ModelContext(store.container), save: { context in
            saves += 1
            XCTAssertEqual(TasteProfileStore.load(defaults: self.defaults), .neutral)
            XCTAssertEqual(PantryStore.load(defaults: self.defaults), [])
            try context.save()
        }, defaults: defaults)

        XCTAssertEqual(saves, 1)
        XCTAssertEqual(result.cabinetAdded, 1)
        XCTAssertTrue(result.tasteProfileRestored)
        XCTAssertEqual(result.pantryAdded, 1)
        XCTAssertEqual(TasteProfileStore.load(defaults: defaults), Self.answered)
        XCTAssertEqual(PantryStore.load(defaults: defaults), [.sugar])
    }

    func testAFailedSaveLeavesPreferencesUntouched() throws {
        let skipped = UserTasteProfile(hasCompletedOnboarding: true)
        TasteProfileStore.save(skipped, defaults: defaults)
        PantryStore.save([.salt], defaults: defaults)
        let backup = try opened(profile: Self.answered, pantry: ["sugar"], cabinet: [Self.campari])
        defer { backup.close() }

        XCTAssertThrowsError(try BackupMerger.merge(backup, into: ModelContext(store.container),
                                                    save: { _ in throw CocoaError(.fileWriteUnknown) },
                                                    defaults: defaults)) { error in
            XCTAssertEqual(error as? BackupError, .restoreFailed)
        }

        XCTAssertEqual(TasteProfileStore.load(defaults: defaults), skipped)
        XCTAssertEqual(PantryStore.load(defaults: defaults), [.salt])
    }

    // MARK: - Restoring the pantry

    func testPantryStaplesAreAddedNotReplaced() throws {
        PantryStore.save([.salt], defaults: defaults)
        let backup = try opened(pantry: ["sugar", "eggs"])
        defer { backup.close() }

        let result = try restore(backup)

        XCTAssertEqual(result.pantryAdded, 2)
        XCTAssertEqual(PantryStore.load(defaults: defaults), [.salt, .sugar, .eggs])
    }

    /// Counts what was new to the phone, not how long the file's list is.
    func testOnlyStaplesNewToThePhoneAreCounted() throws {
        PantryStore.save([.sugar], defaults: defaults)
        let backup = try opened(pantry: ["sugar", "eggs", "eggs", "unicorn"])
        defer { backup.close() }

        XCTAssertEqual(try restore(backup).pantryAdded, 1)
        XCTAssertEqual(PantryStore.load(defaults: defaults), [.sugar, .eggs])
    }

    func testRestoringAPantryTwiceAddsNothing() throws {
        let backup = try opened(pantry: ["sugar", "eggs"])
        defer { backup.close() }
        XCTAssertEqual(try restore(backup).pantryAdded, 2)

        let second = try restore(backup)

        XCTAssertEqual(second.pantryAdded, 0)
        XCTAssertTrue(second.isEmpty)
    }

    func testAPantryOnlyBackupIsNotUpToDate() throws {
        let backup = try opened(pantry: ["sugar"])
        defer { backup.close() }

        let result = try restore(backup)

        XCTAssertGreaterThan(result.pantryAdded, 0)
        XCTAssertFalse(result.isEmpty)
    }

    func testAnUnknownStapleIsIgnoredOnRestore() throws {
        let backup = try opened(pantry: ["sugar", "unicorn"])
        defer { backup.close() }

        XCTAssertEqual(try restore(backup).pantryAdded, 1)
        XCTAssertEqual(PantryStore.load(defaults: defaults), [.sugar])
    }

    // MARK: - Through the view model

    @MainActor
    func testViewModelFinishedStateCarriesTheProfileFlag() async throws {
        let archive = try archive(profile: Self.answered)
        let vm = try makeViewModel()

        await vm.open(url: archive)
        await vm.confirmRestore()

        XCTAssertEqual(vm.state.restoreResult?.tasteProfileRestored, true)
        XCTAssertEqual(TasteProfileStore.load(defaults: defaults), Self.answered)
    }

    @MainActor
    func testViewModelBackupCarriesTheInjectedPreferences() async throws {
        TasteProfileStore.save(Self.answered, defaults: defaults)
        PantryStore.save([.sugar], defaults: defaults)
        let vm = try makeViewModel()

        await vm.makeBackup()

        guard case .ready(let url) = vm.state else { return XCTFail("expected ready, got \(vm.state)") }
        let backup = try BackupReader.open(url, temporaryDirectory: try store.scratch())
        defer { backup.close() }
        XCTAssertEqual(backup.manifest.tasteProfile, Self.answered)
        XCTAssertEqual(backup.manifest.pantry, ["sugar"])
    }

    // MARK: - Helpers

    private static let newerAnswers = UserTasteProfile(sweetness: 0.15, citrus: 0.85, hasCompletedOnboarding: true)
    private static let campari = CabinetRecord(BackupFixtures.cabinetItem())

    /// A hand-made file holding only what is passed, so the rest of the store has nothing to add.
    private func archive(profile: UserTasteProfile? = nil, pantry: [String]? = nil,
                         cabinet: [CabinetRecord] = []) throws -> URL {
        let manifest = BackupManifest(appVersion: "1.0", createdAt: BackupFixtures.date(0), cabinet: cabinet,
                                      tasteProfile: profile, pantry: pantry)
        return try BackupFixtures.archive(manifest: BackupFixtures.encoded(manifest), in: try store.scratch())
    }

    private func opened(profile: UserTasteProfile? = nil, pantry: [String]? = nil,
                        cabinet: [CabinetRecord] = []) throws -> OpenedBackup {
        try BackupReader.open(archive(profile: profile, pantry: pantry, cabinet: cabinet),
                              temporaryDirectory: try store.scratch())
    }

    private func restore(_ backup: OpenedBackup) throws -> RestoreResult {
        try BackupMerger.merge(backup, into: ModelContext(store.container), defaults: defaults)
    }

    @MainActor
    private func makeViewModel() throws -> BackupViewModel {
        BackupViewModel(container: store.container, appVersion: "1.0", temporaryDirectory: try store.scratch(),
                        defaults: defaults)
    }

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
