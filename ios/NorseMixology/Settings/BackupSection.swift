import SwiftUI
import NorseMixologyCore

/// Settings → Your data: make a backup file, or restore from one (Backup spec §4).
/// The share sheet, restore summary and errors are presented from the app root
/// by `BackupPresenter`, so a file opened from Files works on any tab.
struct BackupSection: View {
    @Environment(BackupViewModel.self) private var backup
    @State private var isImporting = false
    /// Seconds since 1970; 0 until the first backup is saved or shared.
    @AppStorage(BackupPresenter.lastBackupKey) private var lastBackup = 0.0

    var body: some View {
        Section {
            Button {
                Task { await backup.makeBackup() }
            } label: {
                HStack {
                    if backup.state == .preparing {
                        Text("Preparing backup…")
                        Spacer()
                        ProgressView()
                    } else {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Back up now")
                                .foregroundStyle(DesignTokens.accent)
                            if lastBackup > 0 {
                                Text("Last backup \(Date(timeIntervalSince1970: lastBackup).formatted(date: .abbreviated, time: .omitted))")
                                    .dsText(.caption)
                                    .foregroundStyle(DesignTokens.textSecondary)
                            }
                        }
                    }
                }
                .frame(minHeight: 44)
            }
            .disabled(backup.isBusy)
            .listRowBackground(DesignTokens.surface)

            Button {
                isImporting = true
            } label: {
                HStack {
                    if backup.state == .reading {
                        Text("Opening backup…")
                        Spacer()
                        ProgressView()
                    } else {
                        Text("Restore from a backup")
                            .foregroundStyle(DesignTokens.accent)
                    }
                }
                .frame(minHeight: 44)
            }
            .disabled(backup.isBusy)
            .listRowBackground(DesignTokens.surface)
        } header: {
            Text("Your data")
                .dsText(.overline)
                .foregroundStyle(DesignTokens.textSecondary)
        } footer: {
            Text("Your iPhone's iCloud backup already includes this app. Use this to keep a copy you control or move to a new phone.")
                .dsText(.caption)
                .foregroundStyle(DesignTokens.textSecondary)
        }
        .fileImporter(isPresented: $isImporting, allowedContentTypes: [.norseMixologyBackup]) { result in
            switch result {
            case .success(let url):
                Task { await backup.open(url: url) }
            case .failure(let error):
                AppLog.backup.error("File picker failed: \(String(describing: error), privacy: .public)")
            }
        }
    }
}
