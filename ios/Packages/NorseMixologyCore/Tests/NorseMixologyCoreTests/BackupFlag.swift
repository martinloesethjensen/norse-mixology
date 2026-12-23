import Foundation
import XCTest

/// The "excluded from backup" flag, as tests set and read it.
enum BackupFlag {
    /// Writes the attribute directly, as `setResourceValues` would but only once.
    /// That call writes it, returns, and writes it again a few milliseconds later
    /// (seen on macOS 27.3), so a flag cleared straight after it can come back.
    static func exclude(_ url: URL, file: StaticString = #filePath, line: UInt = #line) throws {
        let value = try PropertyListSerialization.data(fromPropertyList: "com.apple.backupd", format: .binary, options: 0)
        let status = value.withUnsafeBytes {
            setxattr(url.path, "com.apple.metadata:com_apple_backup_excludeItem", $0.baseAddress, $0.count, 0, 0)
        }
        guard status == 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
        XCTAssertTrue(try isExcluded(url), "the flag did not take", file: file, line: line)
    }

    /// Reads past `URL`'s cache. Anything under a flagged folder reads as flagged too.
    static func isExcluded(_ url: URL) throws -> Bool {
        var item = url
        item.removeAllCachedResourceValues()
        return try item.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup == true
    }
}
