import Foundation

/// The "excluded from backup" flag, as tests set and read it.
enum BackupFlag {
    static func exclude(_ url: URL) throws {
        var item = url
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try item.setResourceValues(values)
    }

    /// Reads past `URL`'s cache. Anything under a flagged folder reads as flagged too.
    static func isExcluded(_ url: URL) throws -> Bool {
        var item = url
        item.removeAllCachedResourceValues()
        return try item.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup == true
    }

    /// Whether the flag goes away. A cleared flag can still be there for a
    /// millisecond or two after `setResourceValues` has returned (seen in tests
    /// on macOS 27.3, mostly when a different `URL` had set it), so this waits,
    /// for at most two seconds.
    static func clears(_ url: URL) throws -> Bool {
        let deadline = Date().addingTimeInterval(2)
        while try isExcluded(url) {
            guard Date() < deadline else { return false }
            usleep(1_000)
        }
        return true
    }
}
