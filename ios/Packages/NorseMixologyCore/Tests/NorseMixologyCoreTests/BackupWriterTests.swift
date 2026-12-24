import XCTest
import SwiftData
@testable import NorseMixologyCore

/// Backup spec §3/§5: the archive format, the writer, temporary-file clean-up
/// and the device-backup check.
final class BackupWriterTests: XCTestCase {
    func testArchivePacksAndUnpacksAFolder() throws {
        let store = try BackupTestStore()
        let archive = try BackupFixtures.archive(manifest: Data("{}".utf8), files: ["photos/a.jpg": Data(repeating: 1, count: 3_000)],
                                                 in: try store.scratch())
        let target = try store.scratch()

        try BackupArchive.unpack(archive, into: target)

        XCTAssertEqual(try Data(contentsOf: target.appendingPathComponent("manifest.json")), Data("{}".utf8))
        XCTAssertEqual(try Data(contentsOf: target.appendingPathComponent("photos/a.jpg")).count, 3_000)
    }

    func testAnArchiveThatUnpacksPastTheLimitIsDamaged() throws {
        let store = try BackupTestStore()
        // A megabyte of zeros compresses to almost nothing: the cap must apply to what comes out.
        let archive = try BackupFixtures.archive(manifest: Data("{}".utf8), files: ["photos/a.jpg": Data(count: 1 << 20)],
                                                 in: try store.scratch())
        XCTAssertLessThan(try XCTUnwrap(archive.resourceValues(forKeys: [.fileSizeKey]).fileSize), 64 << 10)

        XCTAssertThrowsError(try BackupArchive.unpack(archive, into: try store.scratch(), limit: 64 << 10)) { error in
            XCTAssertEqual(error as? BackupError, .damaged)
        }
        XCTAssertNoThrow(try BackupArchive.unpack(archive, into: try store.scratch(), limit: 2 << 20))
    }

    func testAnythingThatIsNotAnArchiveIsRefused() throws {
        let store = try BackupTestStore()
        let folder = try store.scratch()
        let junk = folder.appendingPathComponent("junk.nmbackup")
        try Data("hello".utf8).write(to: junk)
        let empty = folder.appendingPathComponent("empty.nmbackup")
        try Data().write(to: empty)

        for file in [junk, empty, folder.appendingPathComponent("missing.nmbackup")] {
            XCTAssertThrowsError(try BackupArchive.unpack(file, into: try store.scratch())) { error in
                XCTAssertEqual(error as? BackupError, .notABackup, file.lastPathComponent)
            }
        }
    }

    func testTheWriterStoresEverythingWithPhotosAsFiles() throws {
        let store = try BackupTestStore()
        let (_, photoIds) = try BackupFixtures.populate(ModelContext(store.container))
        let now = ISO8601DateFormatter().date(from: "2026-10-17T12:00:00Z")!

        let archive = try BackupWriter.write(container: store.container, appVersion: "1.0", now: now, temporaryDirectory: try store.scratch(),
                                             defaults: store.defaults)

        XCTAssertEqual(archive.lastPathComponent, "Norse Mixology Backup 2026-10-17.nmbackup")
        let unpacked = try store.scratch()
        try BackupArchive.unpack(archive, into: unpacked)
        let manifest = try BackupJSON.decoder().decode(BackupManifest.self, from: Data(contentsOf: unpacked.appendingPathComponent("manifest.json")))
        XCTAssertEqual(manifest.formatVersion, 2)
        XCTAssertEqual(manifest.appVersion, "1.0")
        XCTAssertEqual(manifest.createdAt, now)
        XCTAssertEqual(manifest.cabinet.count, 2)
        XCTAssertEqual(manifest.favourites.count, 1)
        XCTAssertEqual(manifest.shopping.count, 1)
        XCTAssertEqual(manifest.takes.map(\.notes), ["Orange peel."])
        XCTAssertEqual(manifest.photos.map(\.id), photoIds, "oldest first")
        let first = manifest.photos[0]
        XCTAssertEqual(try Data(contentsOf: unpacked.appendingPathComponent(first.fullFile)), BackupFixtures.photoBytes[0].full)
        XCTAssertEqual(try Data(contentsOf: unpacked.appendingPathComponent(first.thumbnailFile)), BackupFixtures.photoBytes[0].thumbnail)
    }

    /// CoreData can hand back a 38-byte reference instead of a photo, with no error.
    /// Packed into a backup, those bytes would make the whole file unrestorable.
    func testAPhotoThatDoesNotDecodeFailsTheExport() throws {
        let store = try BackupTestStore()
        let context = ModelContext(store.container)
        try BackupFixtures.populate(context)
        let reference = Data([2]) + Data(repeating: 0x41, count: 36) + Data([0])
        // Newest, so good photos are already staged when it is reached.
        context.insert(RecipePhoto(recipeId: UUID(), thumbnail: BackupFixtures.photoBytes[0].thumbnail, full: reference,
                                   dateAdded: BackupFixtures.date(7)))
        try context.save()
        let temporary = try store.scratch()

        XCTAssertThrowsError(try BackupWriter.write(container: store.container, appVersion: "1.0", temporaryDirectory: temporary,
                                                    availableSpace: { _ in 50_000_000_000 },
                                                    defaults: store.defaults)) { error in
            XCTAssertEqual(error as? BackupError, .exportFailed)
        }
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: temporary.path), [])
    }

    /// A fetch that fails is not a deleted photo: leaving it out would report a
    /// backup as made while it silently misses data.
    func testAPhotoThatCannotBeFetchedFailsTheExport() throws {
        let store = try BackupTestStore()
        try BackupFixtures.populate(ModelContext(store.container))
        let temporary = try store.scratch()

        XCTAssertThrowsError(try BackupWriter.write(container: store.container, appVersion: "1.0", temporaryDirectory: temporary,
                                                    availableSpace: { _ in 50_000_000_000 }, defaults: store.defaults,
                                                    fetchPhoto: { _, _ in throw CocoaError(.fileReadUnknown) })) { error in
            XCTAssertEqual(error as? BackupError, .exportFailed)
        }
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: temporary.path), [])
    }

    /// Deleted while the export ran: the fetch works and finds nothing.
    func testAPhotoThatIsGoneIsLeftOut() throws {
        let store = try BackupTestStore()
        let (_, photoIds) = try BackupFixtures.populate(ModelContext(store.container))

        let archive = try BackupWriter.write(container: store.container, appVersion: "1.0", temporaryDirectory: try store.scratch(),
                                             defaults: store.defaults, fetchPhoto: { id, context in
            id == photoIds[0] ? nil : try RecipeTakeService.fetchPhoto(id: id, context: context)
        })

        let opened = try BackupReader.open(archive, temporaryDirectory: try store.scratch())
        defer { opened.close() }
        XCTAssertEqual(opened.manifest.photos.map(\.id), [photoIds[1]])
    }

    /// The reader refuses an empty file, so the writer must not pack one.
    func testAnEmptyStoredThumbnailIsRebuiltSoTheBackupCanBeRestored() throws {
        let store = try BackupTestStore()
        let context = ModelContext(store.container)
        let full = BackupFixtures.photoBytes[0].full
        context.insert(RecipePhoto(recipeId: UUID(), thumbnail: Data(), full: full))
        try context.save()

        let archive = try BackupWriter.write(container: store.container, appVersion: "1.0", temporaryDirectory: try store.scratch(),
                                             defaults: store.defaults)

        let opened = try BackupReader.open(archive, temporaryDirectory: try store.scratch())
        defer { opened.close() }
        let photo = try XCTUnwrap(opened.manifest.photos.first)
        XCTAssertNotNil(TestImages.pixelSize(of: try Data(contentsOf: opened.url(for: photo.thumbnailFile))))
        XCTAssertTrue(try Data(contentsOf: opened.url(for: photo.fullFile)) == full)
    }

    /// The export only checks a photo. Re-rendering is the reader's job, so a
    /// photo over the size caps still goes into the file as it is stored.
    func testTheWriterDoesNotReRenderPhotos() throws {
        let store = try BackupTestStore()
        let context = ModelContext(store.container)
        let full = TestImages.jpeg(width: 2_000, height: 1_200)
        let thumbnail = TestImages.jpeg(width: 400, height: 240)
        context.insert(RecipePhoto(recipeId: UUID(), thumbnail: thumbnail, full: full))
        try context.save()

        let archive = try BackupWriter.write(container: store.container, appVersion: "1.0", temporaryDirectory: try store.scratch(),
                                             defaults: store.defaults)

        let unpacked = try store.scratch()
        try BackupArchive.unpack(archive, into: unpacked)
        let manifest = try BackupJSON.decoder().decode(BackupManifest.self, from: Data(contentsOf: unpacked.appendingPathComponent("manifest.json")))
        let photo = try XCTUnwrap(manifest.photos.first)
        XCTAssertTrue(try Data(contentsOf: unpacked.appendingPathComponent(photo.fullFile)) == full)
        XCTAssertTrue(try Data(contentsOf: unpacked.appendingPathComponent(photo.thumbnailFile)) == thumbnail)
    }

    func testAnEmptyStoreGivesAValidBackupWithNothingInIt() throws {
        let store = try BackupTestStore()

        let archive = try BackupWriter.write(container: store.container, appVersion: "1.0", temporaryDirectory: try store.scratch(),
                                             defaults: store.defaults)

        let opened = try BackupReader.open(archive, temporaryDirectory: try store.scratch())
        defer { opened.close() }
        XCTAssertEqual(opened.summary.cabinetItems + opened.summary.favourites + opened.summary.shoppingItems
                       + opened.summary.takes + opened.summary.photos, 0)
    }

    func testOnlyTheArchiveIsLeftBehind() throws {
        let store = try BackupTestStore()
        try BackupFixtures.populate(ModelContext(store.container))
        let temporary = try store.scratch()

        let archive = try BackupWriter.write(container: store.container, appVersion: "1.0", temporaryDirectory: temporary,
                                             defaults: store.defaults)

        let workspace = archive.deletingLastPathComponent()
        XCTAssertTrue(workspace.lastPathComponent.hasPrefix(BackupWriter.temporaryPrefix))
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: workspace.path), [archive.lastPathComponent])
    }

    func testStaleTemporaryFilesAreCleanedUp() throws {
        let store = try BackupTestStore()
        let temporary = try store.scratch()
        let stale = temporary.appendingPathComponent(BackupWriter.temporaryPrefix + "old", isDirectory: true)
        try FileManager.default.createDirectory(at: stale, withIntermediateDirectories: true)
        let unrelated = temporary.appendingPathComponent("keep-me.txt")
        try Data("x".utf8).write(to: unrelated)

        BackupWriter.cleanUpStaleFiles(in: temporary)

        XCTAssertFalse(FileManager.default.fileExists(atPath: stale.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: unrelated.path))
    }

    func testTheStoreIsPutBackIntoDeviceBackups() throws {
        let store = try BackupTestStore()
        let file = try store.scratch().appendingPathComponent("store.sqlite")
        try Data("db".utf8).write(to: file)
        try BackupFlag.exclude(file)

        XCTAssertTrue(StoreBackupCheck.ensureIncluded(file))
        XCTAssertFalse(try BackupFlag.isExcluded(file))
        XCTAssertFalse(StoreBackupCheck.ensureIncluded(file), "nothing to fix the second time")
    }

    func testAFailedWriteIsOutOfSpaceOnlyWhenTheDiskIsNearlyFull() throws {
        let store = try BackupTestStore()
        // A file where the temporary directory should be makes every write fail.
        let blocked = try store.scratch().appendingPathComponent("not-a-directory")
        try Data("x".utf8).write(to: blocked)

        XCTAssertThrowsError(try BackupWriter.write(container: store.container, appVersion: "1.0", temporaryDirectory: blocked,
                                                    availableSpace: { _ in 1_000 },
                                                    defaults: store.defaults)) { error in
            XCTAssertEqual(error as? BackupError, .outOfSpace)
        }
        XCTAssertThrowsError(try BackupWriter.write(container: store.container, appVersion: "1.0", temporaryDirectory: blocked,
                                                    availableSpace: { _ in 50_000_000_000 },
                                                    defaults: store.defaults)) { error in
            XCTAssertEqual(error as? BackupError, .exportFailed)
        }
    }
}
