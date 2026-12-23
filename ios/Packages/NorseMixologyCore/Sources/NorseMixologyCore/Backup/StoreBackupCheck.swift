import Foundation
import SwiftData

/// Makes sure the SwiftData store is included in iCloud/Finder device backups —
/// the "lost my phone" path (Backup spec §1).
public enum StoreBackupCheck {
    /// Clears the "excluded from backup" flag wherever something set it on the
    /// store: the file, its `-wal` and `-shm` sidecars, and the folder of large
    /// values with everything in it. Returns true when it changed anything.
    @discardableResult
    public static func ensureIncluded(_ storeURL: URL) -> Bool {
        var changed = false
        // A folder comes before its contents: they read as flagged while it is.
        for item in items(ofStoreAt: storeURL) where include(item) {
            changed = true
        }
        return changed
    }

    /// The same for the store that `container` has open.
    @discardableResult
    public static func ensureIncluded(in container: ModelContainer) -> Bool {
        guard let storeURL = container.configurations.first?.url else { return false }
        return ensureIncluded(storeURL)
    }

    /// Everything on disk that belongs to the store; some of it may not exist.
    private static func items(ofStoreAt storeURL: URL) -> [URL] {
        let folder = storeURL.deletingLastPathComponent()
        // SwiftData keeps `.externalStorage` values here: `.default_SUPPORT` for `default.store`.
        let support = folder.appendingPathComponent(".\(storeURL.deletingPathExtension().lastPathComponent)_SUPPORT",
                                                    isDirectory: true)
        let sidecars = ["-wal", "-shm"].map { folder.appendingPathComponent(storeURL.lastPathComponent + $0) }
        let supported = FileManager.default.enumerator(at: support, includingPropertiesForKeys: nil)?
            .compactMap { $0 as? URL } ?? []
        return [storeURL] + sidecars + [support] + supported
    }

    private static func include(_ item: URL) -> Bool {
        var url = item
        // `URL` caches resource values, and the flag may have changed since.
        url.removeAllCachedResourceValues()
        guard let values = try? url.resourceValues(forKeys: [.isExcludedFromBackupKey]),
              values.isExcludedFromBackup == true else { return false }
        var newValues = URLResourceValues()
        newValues.isExcludedFromBackup = false
        do {
            try url.setResourceValues(newValues)
            AppLog.backup.notice("Part of the store was excluded from device backup; included it again")
            return true
        } catch {
            AppLog.backup.error("Could not include part of the store in device backup: \(String(describing: error), privacy: .public)")
            return false
        }
    }
}
