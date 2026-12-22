import XCTest

/// The restore tests are only worth as much as this helper: it must copy what a
/// device backup would copy, no more and no less.
final class RestoreImageTests: XCTestCase {
    private let fileManager = FileManager.default
    private var root: URL!
    private var source: URL!
    private var image: URL!

    override func setUpWithError() throws {
        root = fileManager.temporaryDirectory.appendingPathComponent("RestoreImageTests-\(UUID().uuidString)", isDirectory: true)
        source = root.appendingPathComponent("source", isDirectory: true)
        image = root.appendingPathComponent("image", isDirectory: true)
        try fileManager.createDirectory(at: source, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? fileManager.removeItem(at: root)
    }

    func testAFlaggedFolderAndEverythingInsideIsSkipped() throws {
        try write("db", to: "Library/Application Support/Catalog/catalog.sqlite")
        try write("deep", to: "Library/Application Support/Catalog/nested/more.txt")
        try write("store", to: "Library/Application Support/store.sqlite")
        try exclude("Library/Application Support/Catalog")

        try RestoreImage.make(from: source, to: image)

        XCTAssertFalse(exists("Library/Application Support/Catalog"))
        XCTAssertTrue(exists("Library/Application Support/store.sqlite"))
    }

    func testAFlaggedFileIsSkippedButSiblingsAreCopied() throws {
        try write("a", to: "folder/excluded.txt")
        try write("b", to: "folder/kept.txt")
        try exclude("folder/excluded.txt")

        try RestoreImage.make(from: source, to: image)

        XCTAssertFalse(exists("folder/excluded.txt"))
        XCTAssertTrue(exists("folder/kept.txt"))
    }

    func testCachesAndTmpAreSkipped() throws {
        try write("c", to: "Caches/cached.bin")
        try write("t", to: "tmp/scratch.bin")
        // Where an app's caches live when the root is shaped like its container.
        try write("l", to: "Library/Caches/cached.bin")
        // The rule is about those three folders, not every item with such a name.
        try write("n", to: "Documents/tmp/kept.txt")
        try write("k", to: "Documents/Caches")
        try write("a", to: "Library/Application Support/Caches/kept.txt")

        try RestoreImage.make(from: source, to: image)

        XCTAssertFalse(exists("Caches"))
        XCTAssertFalse(exists("tmp"))
        XCTAssertFalse(exists("Library/Caches"))
        XCTAssertTrue(exists("Documents/tmp/kept.txt"))
        XCTAssertTrue(exists("Documents/Caches"))
        XCTAssertTrue(exists("Library/Application Support/Caches/kept.txt"))
    }

    func testHiddenFoldersAreCopied() throws {
        try write("x", to: ".store_SUPPORT/_EXTERNAL_DATA/x")
        try write("h", to: "folder/.hidden")

        try RestoreImage.make(from: source, to: image)

        XCTAssertTrue(exists(".store_SUPPORT/_EXTERNAL_DATA/x"))
        XCTAssertTrue(exists("folder/.hidden"))
    }

    func testFileContentsAreIdentical() throws {
        let bytes = Data((0 ..< 100_000).map { _ in UInt8.random(in: .min ... .max) })
        try write(bytes, to: "folder/blob.bin")
        try write(Data(), to: "folder/empty.bin")

        try RestoreImage.make(from: source, to: image)

        XCTAssertEqual(try Data(contentsOf: image.appendingPathComponent("folder/blob.bin")), bytes)
        XCTAssertEqual(try Data(contentsOf: image.appendingPathComponent("folder/empty.bin")), Data())
    }

    /// `URL` caches resource values, so a flag read once would otherwise stick.
    /// Files under a flagged folder report the flag themselves; a link's flag is
    /// never read, so only the folder's own answer keeps it out of the image.
    func testAFlagSetAfterTheURLWasReadIsStillSeen() throws {
        try write("a", to: "file.txt")
        try link("link", destination: "file.txt")
        let readEarly = try XCTUnwrap(source)
        XCTAssertEqual(try readEarly.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup, false)
        try exclude("")

        try RestoreImage.make(from: readEarly, to: image)

        XCTAssertEqual(try fileManager.contentsOfDirectory(atPath: image.path), [])
    }

    /// A backup keeps a link as a link: what it points at is judged where it lives.
    func testSymlinksAreCopiedAsLinksAndNotFollowed() throws {
        let outside = root.appendingPathComponent("outside", isDirectory: true)
        try fileManager.createDirectory(at: outside, withIntermediateDirectories: true)
        try Data("o".utf8).write(to: outside.appendingPathComponent("outside.txt"))
        try write("e", to: "excluded/secret.txt")
        try exclude("excluded")
        try link("to-outside", destination: outside.path)
        try link("to-excluded", destination: "excluded")
        try link("dangling", destination: "nowhere")

        try RestoreImage.make(from: source, to: image)

        XCTAssertEqual(try destination(of: "to-outside"), outside.path)
        // The flag read through a link is the target's; the link itself is backed up.
        XCTAssertEqual(try destination(of: "to-excluded"), "excluded")
        XCTAssertEqual(try destination(of: "dangling"), "nowhere")
        XCTAssertFalse(exists("excluded"))
    }

    // MARK: - Fixtures

    private func write(_ text: String, to path: String) throws {
        try write(Data(text.utf8), to: path)
    }

    private func write(_ data: Data, to path: String) throws {
        let url = source.appendingPathComponent(path)
        try fileManager.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url)
    }

    /// Flags through a fresh URL, so no other URL's cache learns about it.
    private func exclude(_ path: String) throws {
        var url = URL(fileURLWithPath: source.path + "/" + path)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try url.setResourceValues(values)
    }

    private func link(_ path: String, destination: String) throws {
        try fileManager.createSymbolicLink(atPath: source.appendingPathComponent(path).path, withDestinationPath: destination)
    }

    private func destination(of path: String) throws -> String {
        try fileManager.destinationOfSymbolicLink(atPath: image.appendingPathComponent(path).path)
    }

    private func exists(_ path: String) -> Bool {
        fileManager.fileExists(atPath: image.appendingPathComponent(path).path)
    }
}
