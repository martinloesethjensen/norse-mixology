import Foundation

/// What a new iPhone would receive from a device backup. The simulator cannot run
/// Apple's backup, so this applies the rule to every item instead: nothing flagged
/// `isExcludedFromBackup` (nor anything under a flagged folder), no `Caches`,
/// `tmp` or `Library/Caches` folder, everything else including hidden items.
/// Apart from those three folders it goes by flags, never by names, so the tests
/// see what the code really marked.
enum RestoreImage {
    /// Folders a backup drops whatever their flags, as paths relative to the root.
    /// `Library/Caches` is where they are when the root is an app's container.
    private static let droppedFolders: Set<String> = ["Caches", "tmp", "Library/Caches"]

    /// Copies the tree at `source` into `destination`, which should be new or empty.
    static func make(from source: URL, to destination: URL) throws {
        try FileManager.default.createDirectory(at: destination, withIntermediateDirectories: true)
        guard try !isExcluded(source) else { return }
        for child in try children(of: source) {
            try copy(child, to: child.lastPathComponent, under: destination)
        }
    }

    private static func copy(_ item: URL, to path: String, under destination: URL) throws {
        if droppedFolders.contains(path), try isFolder(item) { return }
        let target = destination.appendingPathComponent(path)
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
            try copy(child, to: "\(path)/\(child.lastPathComponent)", under: destination)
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
