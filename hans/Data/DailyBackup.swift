import Foundation
import SwiftData

/// Saves a backup to the user's chosen folder the first time hans opens each
/// day. iOS can't promise to run the app at a set time, so opening it is the
/// trigger. Every backup is a new file and old ones are never deleted.
@MainActor
struct DailyBackup {
    enum Key {
        static let folder = "backupFolder"
        static let folderName = "backupFolderName"
        static let lastBackup = "lastBackup"
        static let lastDay = "lastDailyBackupDay"
        static let failed = "dailyBackupFailed"
    }

    private static var isRunning = false

    var defaults = UserDefaults.hans

    /// `lastBackup` is the saved time of the last backup, or 0 if there is none.
    static func isBackedUp(on day: LocalDay, lastBackup: Double) -> Bool {
        lastBackup > 0 && LocalDay(Date(timeIntervalSince1970: lastBackup)) == day
    }

    /// Remembers the folder, so it only has to be chosen once.
    func setFolder(_ url: URL) throws {
        let bookmark = try BackupFile.withAccess(to: url) { try url.bookmarkData() }
        defaults.set(bookmark, forKey: Key.folder)
        defaults.set(url.lastPathComponent, forKey: Key.folderName)
        defaults.removeObject(forKey: Key.lastDay)
        defaults.set(false, forKey: Key.failed)
    }

    /// Does nothing if no folder is chosen, today's backup is done, or there is
    /// nothing to back up. After a failure, the next opening tries again.
    func runIfDue(_ store: ExpenseStore, date: Date = .current) async {
        let today = LocalDay(date).key
        guard !Self.isRunning,
              let bookmark = defaults.data(forKey: Key.folder),
              defaults.integer(forKey: Key.lastDay) != today
        else { return }
        Self.isRunning = true
        defer { Self.isRunning = false }

        do {
            let backup = try store.makeBackup()
            guard !backup.isEmpty else { return }
            let data = try backup.encoded()
            let name = BackupFile.name(for: date)
            let renewed = try await Task.detached {
                try Self.write(data, named: name, using: bookmark)
            }.value
            if let renewed { defaults.set(renewed, forKey: Key.folder) }
            defaults.set(today, forKey: Key.lastDay)
            defaults.set(date.timeIntervalSince1970, forKey: Key.lastBackup)
            defaults.set(false, forKey: Key.failed)
        } catch {
            defaults.set(true, forKey: Key.failed)
        }
    }

    /// Returns a new bookmark when iOS says the saved one is out of date.
    private nonisolated static func write(_ data: Data, named name: String, using bookmark: Data) throws -> Data? {
        var isStale = false
        let folder = try URL(resolvingBookmarkData: bookmark, bookmarkDataIsStale: &isStale)
        // A deleted folder can still be found in the bin. Don't back up there.
        guard !folder.pathComponents.contains(".Trash") else { throw CocoaError(.fileNoSuchFile) }
        try BackupFile.write(data, named: name, to: folder)
        return isStale ? try? BackupFile.withAccess(to: folder) { try folder.bookmarkData() } : nil
    }
}

extension UserDefaults {
    /// The app's settings. UI tests get their own, like their expense store.
    static let hans: UserDefaults = {
        #if DEBUG
        if let name = ProcessInfo.processInfo.environment["HANS_TEST_STORE"],
           let defaults = UserDefaults(suiteName: name) {
            return defaults
        }
        #endif
        return .standard
    }()
}
