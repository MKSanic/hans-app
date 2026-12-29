import Foundation
import SwiftData

/// Every change is written to disk before it returns. If that fails, the change
/// is undone and the error is thrown, so the app never shows an unsaved expense.
@MainActor
struct ExpenseStore {
    let context: ModelContext

    func add(
        cents: Int,
        category: ExpenseCategory,
        date: Date = .current,
        timeZone: TimeZone = .autoupdatingCurrent
    ) throws {
        context.insert(Expense(cents: cents, category: category, date: date, timeZone: timeZone))
        try save()
    }

    func update(_ expense: Expense, cents: Int, category: ExpenseCategory) throws {
        expense.cents = cents
        expense.category = category
        try save()
    }

    func delete(_ expense: Expense) throws {
        context.delete(expense)
        try save()
    }

    func makeBackup() throws -> Backup {
        let expenses = try context.fetch(FetchDescriptor<Expense>(sortBy: [SortDescriptor(\.createdAt)]))
        return Backup(expenses: expenses.map(\.record))
    }

    func missingRecords(in backup: Backup) throws -> [Backup.Record] {
        let existing = Set(try context.fetch(FetchDescriptor<Expense>()).map(\.id))
        return backup.expenses.filter { !existing.contains($0.id) }
    }

    /// Adds the expenses that aren't here yet and returns how many. Existing
    /// ones are left alone, so restoring twice never duplicates or loses any.
    func restore(_ backup: Backup) throws -> Int {
        let missing = try missingRecords(in: backup)
        missing.forEach { context.insert(Expense(record: $0)) }
        try save()
        return missing.count
    }

    private func save() throws {
        do {
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }
}

extension ExpenseStore {
    static func makeContainer() throws -> ModelContainer {
        #if DEBUG
        // UI tests use their own file so they never touch the normal data.
        if let name = ProcessInfo.processInfo.environment["HANS_TEST_STORE"] {
            return try makeContainer(at: .cachesDirectory.appending(path: "\(name).store"))
        }
        #endif
        return try makeContainer(ModelConfiguration("hans"))
    }

    static func makeContainer(at url: URL) throws -> ModelContainer {
        try makeContainer(ModelConfiguration(url: url))
    }

    private static func makeContainer(_ configuration: ModelConfiguration) throws -> ModelContainer {
        let container = try ModelContainer(for: Expense.self, configurations: configuration)
        container.mainContext.autosaveEnabled = false
        return container
    }
}
