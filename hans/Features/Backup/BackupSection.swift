import SwiftData
import SwiftUI

/// Sets up the daily backup, saves one by hand, and restores from a file.
struct BackupSection: View {
    let today: LocalDay

    @Environment(\.modelContext) private var context
    @Query private var expenses: [Expense]
    @Query private var plans: [BudgetPlan]
    @Query private var trips: [Trip]
    @AppStorage(DailyBackup.Key.lastBackup, store: .hans) private var lastBackup = 0.0
    @AppStorage(DailyBackup.Key.folderName, store: .hans) private var folderName: String?
    @AppStorage(DailyBackup.Key.failed, store: .hans) private var dailyBackupFailed = false

    @State private var document: BackupDocument?
    @State private var isChoosingFolder = false
    @State private var isExporting = false
    @State private var isImporting = false
    @State private var backupToRestore: Backup?
    @State private var missingSummary = ""
    @State private var restoreResult: String?
    @State private var errorMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Backup")
                .font(.title3.bold())
                .accessibilityAddTraits(.isHeader)

            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(status)
                        .fontWeight(.medium)
                        .foregroundStyle(
                            DailyBackup.isBackedUp(on: today, lastBackup: lastBackup) ? Theme.onTrack : Theme.farOver
                        )
                        .accessibilityIdentifier("backup-status")
                    Text(explanation)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    if dailyBackupFailed {
                        Label(
                            "The daily backup didn't work. hans will try again next time you open it. If this stays, choose the folder again.",
                            systemImage: "exclamationmark.triangle"
                        )
                        .font(.subheadline)
                        .padding(.top, 4)
                        .accessibilityIdentifier("backup-failed")
                    }
                }

                Button(action: export) {
                    Text("Back up now")
                        // White is unreadable on the pale dark-mode accent.
                        .foregroundStyle(hasNothing ? Color.secondary : Theme.background)
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 36)
                }
                .buttonStyle(.borderedProminent)
                .disabled(hasNothing)
                .fileExporter(
                    isPresented: $isExporting,
                    document: document,
                    contentType: .json,
                    defaultFilename: BackupFile.name(for: .current),
                    onCompletion: exported
                )

                Button(folderName == nil ? "Back up every day" : "Change daily backup folder") {
                    isChoosingFolder = true
                }
                .frame(maxWidth: .infinity, minHeight: 44)
                .fileImporter(
                    isPresented: $isChoosingFolder,
                    allowedContentTypes: [.folder],
                    onCompletion: folderChosen
                )

                Button("Restore from a file") { isImporting = true }
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .fileImporter(
                        isPresented: $isImporting,
                        allowedContentTypes: [.json],
                        onCompletion: imported
                    )

                if let restoreResult {
                    Text(restoreResult)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("restore-result")
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.surface, in: .rect(cornerRadius: Theme.cornerRadius))
            .overlay {
                RoundedRectangle(cornerRadius: Theme.cornerRadius)
                    .strokeBorder(Theme.border)
            }
        }
        .alert(
            "Restore \(missingSummary)?",
            isPresented: isPresent($backupToRestore),
            presenting: backupToRestore
        ) { backup in
            Button("Restore") { restore(backup) }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("They're in the backup but not on this iPhone, including any you deleted. Nothing already here will change.")
        }
        .alert("Something went wrong", isPresented: isPresent($errorMessage), presenting: errorMessage) { _ in
            Button("OK", role: .cancel) {}
        } message: { message in
            Text(message)
        }
    }

    private var hasNothing: Bool { expenses.isEmpty && plans.isEmpty && trips.isEmpty }

    private var status: String {
        guard lastBackup > 0 else { return "Not backed up yet" }
        let date = Date(timeIntervalSince1970: lastBackup)
        return "Last backup: \(date.formatted(date: .abbreviated, time: .shortened))"
    }

    private var explanation: String {
        guard let folderName else {
            return "Tap Back up every day and choose a folder in iCloud Drive, so your expenses are safe if you lose this iPhone or delete hans."
        }
        return "hans backs up to \u{201C}\(folderName)\u{201D} the first time you open it each day."
    }

    private func folderChosen(_ result: Result<URL, Error>) {
        do {
            try DailyBackup().setFolder(try result.get())
            Task { await DailyBackup().runIfDue(ExpenseStore(context: context)) }
        } catch {
            errorMessage = "That folder couldn't be used. Please choose another one."
        }
    }

    private func export() {
        restoreResult = nil
        do {
            document = BackupDocument(data: try ExpenseStore(context: context).makeBackup().encoded())
            isExporting = true
        } catch {
            errorMessage = "The backup couldn't be made. Please try again."
        }
    }

    private func exported(_ result: Result<URL, Error>) {
        switch result {
        case .success: lastBackup = Date.current.timeIntervalSince1970
        case .failure: errorMessage = "The backup wasn't saved. Please try again."
        }
    }

    private func imported(_ result: Result<URL, Error>) {
        restoreResult = nil
        Task {
            do {
                let url = try result.get()
                // Off the main thread, because iCloud may need to download it.
                let data = try await Task.detached { try BackupFile.read(url) }.value
                let backup = try Backup(data: data)
                let missing = try ExpenseStore(context: context).missing(in: backup)
                missingSummary = summary(missing)
                if missing.isEmpty {
                    restoreResult = "Everything in that backup is already here."
                } else {
                    backupToRestore = backup
                }
            } catch let error as BackupError {
                errorMessage = error.localizedDescription
            } catch {
                errorMessage = "The file couldn't be opened. Please try again."
            }
        }
    }

    private func restore(_ backup: Backup) {
        do {
            restoreResult = "Restored \(summary(try ExpenseStore(context: context).restore(backup)))."
        } catch {
            errorMessage = "Nothing was restored. Please try again."
        }
    }

    /// "3 expenses, your budget settings and 1 trip"
    private func summary(_ backup: Backup) -> String {
        let count = backup.expenses.count
        var parts: [String] = []
        if count > 0 { parts.append(count == 1 ? "1 expense" : "\(count) expenses") }
        if backup.hasBudget { parts.append("your budget settings") }
        let trips = backup.trips?.count ?? 0
        if trips > 0 { parts.append(trips == 1 ? "1 trip" : "\(trips) trips") }
        return [parts.dropLast().joined(separator: ", "), parts.last ?? ""]
            .filter { !$0.isEmpty }
            .joined(separator: " and ")
    }

    private func isPresent<Value>(_ value: Binding<Value?>) -> Binding<Bool> {
        Binding(get: { value.wrappedValue != nil }, set: { if !$0 { value.wrappedValue = nil } })
    }
}
