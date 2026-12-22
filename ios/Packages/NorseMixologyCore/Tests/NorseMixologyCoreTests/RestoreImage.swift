import Foundation

/// What a new iPhone would receive from a device backup. The simulator cannot run
/// Apple's backup, so this applies the rule to every item instead: nothing flagged
/// `isExcludedFromBackup` (nor anything under a flagged folder), no top-level
/// `Caches` or `tmp` folder, everything else including hidden items. It goes by
/// flags, never by file names, so the tests see what the code really marked.
enum RestoreImage {
    private static let droppedTopLevelFolders: Set<String> = ["Caches", "tmp"]

    /// Copies the tree at `source` into `destination`, which should be new or empty.
    static func make(from source: URL, to destination: URL) throws {
        try FileManager.default.createDirectory(at: destination, withIntermediateDirectories: true)
        guard try !isExcluded(source) else { return }
        for child in try children(of: source) {
            if droppedTopLevelFolders.contains(child.lastPathComponent), try isFolder(child) { continue }
            try copy(child, into: destination)
        }
    }

    private static func copy(_ item: URL, into folder: URL) throws {
        let target = folder.appendingPathComponent(item.lastPathComponent)
        // A link is backed up as a link, never followed. Its exclusion flag is not
        // read, because `URL` would answer with the flag of whatever it points at.
        if try isLink(item) {
            try FileManager.default.copyItem(at: item, to: target)
            return
        }
        guard try !isExcluded(item) else { return }
        guard try isFolder(item) else {
            try FileManager.default.copyItem(at: item, to: target)
            return
        }
        try FileManager.default.createDirectory(at: target, withIntermediateDirectories: false)
        for child in try children(of: item) {
            try copy(child, into: target)
        }
    }

    /// Hidden items are listed too: SwiftData keeps large values in a dot-folder.
    private static func children(of folder: URL) throws -> [URL] {
        try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
    }

    private static func isExcluded(_ url: URL) throws -> Bool {
        try values(of: url, .isExcludedFromBackupKey).isExcludedFromBackup == true
    }

    private static func isFolder(_ url: URL) throws -> Bool {
        try values(of: url, .isDirectoryKey).isDirectory == true
    }

    private static func isLink(_ url: URL) throws -> Bool {
        try values(of: url, .isSymbolicLinkKey).isSymbolicLink == true
    }

    /// `URL` caches resource values, so a flag set since the last read would be missed.
    private static func values(of url: URL, _ key: URLResourceKey) throws -> URLResourceValues {
        var fresh = url
        fresh.removeAllCachedResourceValues()
        return try fresh.resourceValues(forKeys: [key])
    }
}
