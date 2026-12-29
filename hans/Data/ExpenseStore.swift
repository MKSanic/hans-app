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
        details: String = "",
        date: Date = .current,
        timeZone: TimeZone = .autoupdatingCurrent
    ) throws {
        context.insert(Expense(cents: cents, category: category, details: details, date: date, timeZone: timeZone))
        try save()
    }

    func update(_ expense: Expense, cents: Int, category: ExpenseCategory, details: String) throws {
        expense.cents = cents
        expense.category = category
        expense.details = details
        try save()
    }

    func delete(_ expense: Expense) throws {
        context.delete(expense)
        try save()
    }

    /// Nil removes the month's income, so its projection applies again.
    func setIncome(_ cents: Int?, for month: Month) throws {
        let key = month.key
        let existing = try context.fetch(FetchDescriptor<MonthlyIncome>(predicate: #Predicate { $0.month == key })).first
        if let cents {
            if let existing {
                existing.cents = cents
            } else {
                context.insert(MonthlyIncome(.init(month: key, cents: cents)))
            }
        } else if let existing {
            context.delete(existing)
        }
        try save()
    }

    /// Applies from the current month, so earlier months keep the plan they had.
    func setPlan(projectedIncomeCents: Int, spendingPercent: Int, date: Date = .current) throws {
        let key = LocalDay(date).month.key
        let existing = try context.fetch(FetchDescriptor<BudgetPlan>(predicate: #Predicate { $0.month == key })).first
        if let existing {
            existing.projectedIncomeCents = projectedIncomeCents
            existing.spendingPercent = spendingPercent
        } else {
            context.insert(BudgetPlan(.init(
                month: key, projectedIncomeCents: projectedIncomeCents, spendingPercent: spendingPercent
            )))
        }
        try save()
    }

    func makeBackup() throws -> Backup {
        Backup(
            expenses: try context.fetch(FetchDescriptor<Expense>(sortBy: [SortDescriptor(\.createdAt)])).map(\.record),
            incomes: try context.fetch(FetchDescriptor<MonthlyIncome>(sortBy: [SortDescriptor(\.month)])).map(\.record),
            plans: try context.fetch(FetchDescriptor<BudgetPlan>(sortBy: [SortDescriptor(\.month)])).map(\.record)
        )
    }

    /// The part of a backup that isn't on this iPhone.
    func missing(in backup: Backup) throws -> Backup {
        let current = try makeBackup()
        let ids = Set(current.expenses.map(\.id))
        let incomeMonths = Set((current.incomes ?? []).map(\.month))
        let planMonths = Set((current.plans ?? []).map(\.month))
        return Backup(
            expenses: backup.expenses.filter { !ids.contains($0.id) },
            incomes: (backup.incomes ?? []).filter { !incomeMonths.contains($0.month) },
            plans: (backup.plans ?? []).filter { !planMonths.contains($0.month) }
        )
    }

    /// Adds what isn't here yet and returns it. Existing entries are left alone,
    /// so restoring twice never duplicates or loses any.
    @discardableResult
    func restore(_ backup: Backup) throws -> Backup {
        let missing = try self.missing(in: backup)
        missing.expenses.forEach { context.insert(Expense(record: $0)) }
        missing.incomes?.forEach { context.insert(MonthlyIncome($0)) }
        missing.plans?.forEach { context.insert(BudgetPlan($0)) }
        try save()
        return missing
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
        let container = try ModelContainer(
            for: Expense.self, MonthlyIncome.self, BudgetPlan.self,
            configurations: configuration
        )
        container.mainContext.autosaveEnabled = false
        return container
    }
}
