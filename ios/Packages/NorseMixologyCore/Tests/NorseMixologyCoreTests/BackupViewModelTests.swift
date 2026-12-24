import XCTest
import SwiftData
@testable import NorseMixologyCore

/// Backup spec §3/§4: the states the Settings screen and restore sheet follow.
@MainActor
final class BackupViewModelTests: XCTestCase {
    private func makeViewModel(_ store: BackupTestStore, onRestored: @escaping @MainActor () -> Void = {}) throws -> BackupViewModel {
        BackupViewModel(container: store.container, appVersion: "1.0", temporaryDirectory: try store.scratch(),
                        defaults: store.defaults, onRestored: onRestored)
    }

    func testMakingABackupEndsReadyWithAFile() async throws {
        let store = try BackupTestStore()
        try BackupFixtures.populate(store.container.mainContext)
        let vm = try makeViewModel(store)

        await vm.makeBackup()

        guard case .ready(let url) = vm.state else { return XCTFail("expected ready, got \(vm.state)") }
        XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
        vm.cancel()
        XCTAssertEqual(vm.state, .idle)
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path), "dismissing removes the file")
    }

    func testAnUnsavedEditIsIncludedInTheBackup() async throws {
        let store = try BackupTestStore()
        let recipeId = UUID()
        store.container.mainContext.insert(RecipeTake(recipeId: recipeId, recipeName: "A", rating: 3, notes: "typed just now"))
        let vm = try makeViewModel(store)

        await vm.makeBackup()

        guard case .ready(let url) = vm.state else { return XCTFail("expected ready, got \(vm.state)") }
        let opened = try BackupReader.open(url, temporaryDirectory: try store.scratch())
        defer { opened.close() }
        XCTAssertEqual(opened.manifest.takes.map(\.notes), ["typed just now"])
    }

    /// Without the save, the export would read the store as it was before the edit.
    func testABackupFailsWhenPendingEditsCannotBeSaved() async throws {
        let store = try BackupTestStore()
        store.container.mainContext.insert(RecipeTake(recipeId: UUID(), recipeName: "A", rating: 3, notes: "typed just now"))
        let temporary = try store.scratch()
        let vm = BackupViewModel(container: store.container, appVersion: "1.0", temporaryDirectory: temporary,
                                 save: { _ in throw CocoaError(.fileWriteUnknown) }, defaults: store.defaults)

        await vm.makeBackup()

        XCTAssertEqual(vm.state, .failed(.exportFailed))
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: temporary.path), [])
    }

    func testOpeningAndRestoringReportsTheResultAndRefreshes() async throws {
        let source = try BackupTestStore()
        try BackupFixtures.populate(ModelContext(source.container))
        let archive = try BackupWriter.write(container: source.container, appVersion: "1.0", temporaryDirectory: try source.scratch(),
                                             defaults: source.defaults)
        let target = try BackupTestStore()
        var refreshes = 0
        let vm = try makeViewModel(target) { refreshes += 1 }

        await vm.open(url: archive)
        guard case .opened(let summary) = vm.state else { return XCTFail("expected opened, got \(vm.state)") }
        XCTAssertEqual(summary.photos, 2)

        await vm.confirmRestore()

        guard case .finished(let result) = vm.state else { return XCTFail("expected finished, got \(vm.state)") }
        XCTAssertEqual(result.photosAdded, 2)
        XCTAssertEqual(refreshes, 1)
        XCTAssertEqual(try target.container.mainContext.fetchCount(FetchDescriptor<CabinetItem>()), 2)

        await vm.open(url: archive)
        await vm.confirmRestore()
        XCTAssertEqual(vm.state, .finished(RestoreResult()), "the same file again changes nothing")
    }

    /// The Settings reload and the recipe refresh hang on a restore like this being reported.
    func testARestoreThatOnlyChangesPreferencesIsReportedAndRefreshes() async throws {
        let store = try BackupTestStore()
        let manifest = BackupManifest(appVersion: "1.0", createdAt: BackupFixtures.date(0),
                                      tasteProfile: UserTasteProfile(sweetness: 0.85, hasCompletedOnboarding: true),
                                      pantry: ["sugar"])
        let archive = try BackupFixtures.archive(manifest: BackupFixtures.encoded(manifest), in: try store.scratch())
        var refreshes = 0
        let vm = try makeViewModel(store) { refreshes += 1 }

        await vm.open(url: archive)
        await vm.confirmRestore()

        var expected = RestoreResult()
        expected.tasteProfileRestored = true
        expected.pantryAdded = 1
        XCTAssertEqual(vm.state.restoreResult, expected)
        XCTAssertEqual(refreshes, 1)
    }

    func testABadFileFails() async throws {
        let store = try BackupTestStore()
        let junk = try store.scratch().appendingPathComponent("junk.nmbackup")
        try Data("nope".utf8).write(to: junk)
        let vm = try makeViewModel(store)

        await vm.open(url: junk)

        XCTAssertEqual(vm.state, .failed(.notABackup))
        vm.cancel()
        XCTAssertEqual(vm.state, .idle)
    }

    func testRestoreOnlyRunsFromAnOpenedBackup() async throws {
        let store = try BackupTestStore()
        let vm = try makeViewModel(store)

        await vm.confirmRestore()

        XCTAssertEqual(vm.state, .idle)
    }

    func testOpeningASecondFileReplacesTheFirstAndCleansUp() async throws {
        let store = try BackupTestStore()
        let first = BackupFixtures.validManifest()
        let second = BackupFixtures.validManifest()
        let firstArchive = try BackupFixtures.archive(manifest: BackupFixtures.encoded(first.manifest), files: first.files, in: try store.scratch())
        var secondManifest = second.manifest
        secondManifest.takes.append(TakeRecord(id: UUID(), recipeId: UUID(), recipeName: "B", rating: 1, notes: "", updatedAt: BackupFixtures.date(1)))
        let secondArchive = try BackupFixtures.archive(manifest: BackupFixtures.encoded(secondManifest), files: second.files, in: try store.scratch())
        let temporary = try store.scratch()
        let vm = BackupViewModel(container: store.container, appVersion: "1.0", temporaryDirectory: temporary,
                                 defaults: store.defaults)

        await vm.open(url: firstArchive)
        await vm.open(url: secondArchive)

        guard case .opened(let summary) = vm.state else { return XCTFail("expected opened, got \(vm.state)") }
        XCTAssertEqual(summary.takes, 2)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: temporary.path).count, 1, "first folder removed")
        vm.cancel()
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: temporary.path), [])
    }

    // MARK: - Final review fixes

    func testRestoreUpdatesWhatTheMainContextShows() async throws {
        let store = try BackupTestStore()
        let recipeId = UUID()
        store.container.mainContext.insert(RecipeTake(recipeId: recipeId, recipeName: "A", rating: 2, notes: "old", updatedAt: BackupFixtures.date(1)))
        try store.container.mainContext.save()
        XCTAssertEqual(RecipeTakeService.take(for: recipeId, context: store.container.mainContext)?.notes, "old")
        let manifest = BackupManifest(appVersion: "1.0", createdAt: BackupFixtures.date(0), takes: [
            TakeRecord(id: UUID(), recipeId: recipeId, recipeName: "A", rating: 5, notes: "new", updatedAt: BackupFixtures.date(50)),
        ])
        let archive = try BackupFixtures.archive(manifest: BackupFixtures.encoded(manifest), in: try store.scratch())
        let vm = try makeViewModel(store)

        await vm.open(url: archive)
        await vm.confirmRestore()

        XCTAssertEqual(vm.state.restoreResult?.takesUpdated, 1)
        XCTAssertEqual(RecipeTakeService.take(for: recipeId, context: store.container.mainContext)?.notes, "new")
    }

    func testAFailedRestoreIsShownInTheRestoreSheetAndChangesNothing() async throws {
        let source = try BackupTestStore()
        try BackupFixtures.populate(ModelContext(source.container))
        let archive = try BackupWriter.write(container: source.container, appVersion: "1.0", temporaryDirectory: try source.scratch(),
                                             defaults: source.defaults)
        let target = try BackupTestStore()
        target.container.mainContext.insert(BackupFixtures.cabinetItem(name: "Mine"))
        let vm = BackupViewModel(container: target.container, appVersion: "1.0", temporaryDirectory: try target.scratch(),
                                 save: { _ in throw CocoaError(.fileWriteUnknown) }, defaults: target.defaults)

        await vm.open(url: archive)
        await vm.confirmRestore()

        XCTAssertEqual(vm.state, .restoreFailed(.restoreFailed))
        XCTAssertEqual(try target.container.mainContext.fetch(FetchDescriptor<CabinetItem>()).map(\.displayName), ["Mine"],
                       "the user's own item is kept; nothing from the backup")
        XCTAssertEqual(try ModelContext(target.container).fetchCount(FetchDescriptor<RecipePhoto>()), 0)
    }

    func testAFileOpenedFromFilesIsRemovedFromTheInbox() async throws {
        let store = try BackupTestStore()
        let inbox = try store.scratch().appendingPathComponent("Documents/Inbox", isDirectory: true)
        try FileManager.default.createDirectory(at: inbox, withIntermediateDirectories: true)
        let valid = BackupFixtures.validManifest()
        let made = try BackupFixtures.archive(manifest: BackupFixtures.encoded(valid.manifest), files: valid.files, in: try store.scratch())
        let copy = inbox.appendingPathComponent("Norse Mixology Backup 2026-10-17.nmbackup")
        try FileManager.default.copyItem(at: made, to: copy)
        let junk = inbox.appendingPathComponent("junk.nmbackup")
        try Data("x".utf8).write(to: junk)
        let vm = try makeViewModel(store)

        await vm.open(url: copy)
        XCTAssertFalse(FileManager.default.fileExists(atPath: copy.path))
        vm.cancel()
        await vm.open(url: junk)
        XCTAssertFalse(FileManager.default.fileExists(atPath: junk.path), "removed even when refused")
        XCTAssertTrue(FileManager.default.fileExists(atPath: made.path), "files outside the Inbox are never removed")
    }

    // MARK: - Small fixes

    func testAFileThatCannotBeReadSaysSoInsteadOfNotABackup() async throws {
        let store = try BackupTestStore()
        let missing = try store.scratch().appendingPathComponent("gone.nmbackup")
        let vm = try makeViewModel(store)

        await vm.open(url: missing)

        XCTAssertEqual(vm.state, .failed(.couldNotRead))
    }

    func testOpeningAFileWhileABackupIsReadyKeepsTheSharedFile() async throws {
        let store = try BackupTestStore()
        try BackupFixtures.populate(store.container.mainContext)
        let vm = try makeViewModel(store)
        await vm.makeBackup()
        guard case .ready(let shared) = vm.state else { return XCTFail("expected ready, got \(vm.state)") }
        let valid = BackupFixtures.validManifest()
        let other = try BackupFixtures.archive(manifest: BackupFixtures.encoded(valid.manifest), files: valid.files, in: try store.scratch())

        await vm.open(url: other)

        XCTAssertTrue(FileManager.default.fileExists(atPath: shared.path), "a share or AirDrop may still be reading it")
    }
}
