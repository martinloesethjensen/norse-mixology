import SwiftUI
import NorseMixologyCore

/// Presents the backup share sheet, restore summary and errors from the app root,
/// so a `.nmbackup` opened from Files or AirDrop shows its summary on any tab.
struct BackupPresenter: ViewModifier {
    static let lastBackupKey = "lastBackupDate"

    @Environment(BackupViewModel.self) private var backup
    /// Held for the sheet's whole lifetime, so the share sheet never goes blank while it animates out.
    @State private var sharedFile: SharedFile?

    private struct SharedFile: Identifiable {
        let url: URL
        var id: URL { url }
    }

    func body(content: Content) -> some View {
        content
            .onChange(of: backup.state) { _, state in
                if case .ready(let url) = state { sharedFile = SharedFile(url: url) }
            }
            .sheet(item: $sharedFile, onDismiss: { backup.cancel() }) { file in
                ActivityView(items: [file.url]) { completed in
                    if completed {
                        UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: Self.lastBackupKey)
                    }
                    sharedFile = nil
                }
                    .presentationDetents([.medium, .large])
            }
            .sheet(isPresented: isRestoring) {
                RestoreSummarySheet()
            }
            .alert("Backup", isPresented: isFailed) {
                Button("OK") { backup.cancel() }
            } message: {
                Text(failureMessage)
            }
            .onOpenURL { url in
                guard url.pathExtension.lowercased() == "nmbackup" else { return }
                Task { await backup.open(url: url) }
            }
    }

    private var isRestoring: Binding<Bool> {
        Binding(
            get: {
                switch backup.state {
                case .opened, .restoring, .finished, .restoreFailed: return true
                default: return false
                }
            },
            set: { if !$0 { backup.cancel() } }
        )
    }

    private var isFailed: Binding<Bool> {
        Binding(
            get: { if case .failed = backup.state { return true } else { return false } },
            set: { if !$0 { backup.cancel() } }
        )
    }

    private var failureMessage: LocalizedStringKey {
        guard case .failed(let error) = backup.state else { return "Something went wrong." }
        switch error {
        case .notABackup: return "This file isn't a Norse Mixology backup."
        case .newerVersion: return "This backup was made by a newer version of the app. Update the app to restore it."
        case .damaged: return "This backup is damaged and can't be restored."
        case .outOfSpace: return "There isn't enough free space. Free some space and try again."
        case .couldNotRead: return "Couldn't open this file. If it's in iCloud Drive, check your connection and try again."
        case .exportFailed: return "Couldn't create the backup. Close the app, open it again and try once more."
        case .restoreFailed: return "Couldn't restore. Nothing was changed."
        }
    }
}

extension View {
    func backupPresenter() -> some View {
        modifier(BackupPresenter())
    }
}
