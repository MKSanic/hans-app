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
        tripID: UUID? = nil,
        local: LocalPrice? = nil,
        date: Date = .current,
        timeZone: TimeZone = .autoupdatingCurrent
    ) throws {
        let expense = Expense(cents: cents, category: category, details: details, date: date, timeZone: timeZone)
        expense.setTrip(tripID, local: local)
        context.insert(expense)
        try save()
    }

    func update(
        _ expense: Expense,
        cents: Int,
        category: ExpenseCategory,
        details: String,
        tripID: UUID?,
        local: LocalPrice?
    ) throws {
        expense.cents = cents
        expense.category = category
        expense.details = details
        expense.setTrip(tripID, local: local)
        try save()
    }

    func delete(_ expense: Expense) throws {
        context.delete(expense)
        try save()
    }

    func startTrip(
        name: String,
        currency: Currency,
        rate: ExchangeRate,
        budgetCents: Int? = nil,
        plannedEndDay: LocalDay? = nil,
        date: Date = .current
    ) throws {
        try requireNoActiveTrip()
        context.insert(Trip(
            name: name, currency: currency, rate: rate,
            budgetCents: budgetCents, plannedEndDay: plannedEndDay, date: date
        ))
        try save()
    }

    /// A new rate applies from now on: expenses already recorded keep theirs.
    /// `endDay` ends the trip, and nil keeps it on or resumes it.
    func update(
        _ trip: Trip,
        name: String,
        currency: Currency,
        rate: ExchangeRate,
        budgetCents: Int?,
        plannedEndDay: LocalDay?,
        endDay: LocalDay?
    ) throws {
        if !trip.isActive, endDay == nil { try requireNoActiveTrip() }
        if currency != trip.currency, try expenses(on: trip).contains(where: { $0.local != nil }) {
            throw TripError.currencyInUse
        }
        trip.name = name
        trip.currency = currency
        trip.rate = rate
        trip.budgetCents = budgetCents
        trip.plannedEndDay = plannedEndDay?.key
        trip.endDay = endDay?.key
        try save()
    }

    /// Only for a trip without expenses, so none can lose its trip.
    func delete(_ trip: Trip) throws {
        guard try expenses(on: trip).isEmpty else { throw TripError.hasExpenses }
        context.delete(trip)
        try save()
    }

    private func expenses(on trip: Trip) throws -> [Expense] {
        let id: UUID? = trip.id
        return try context.fetch(FetchDescriptor<Expense>(predicate: #Predicate { $0.tripID == id }))
    }

    private func requireNoActiveTrip() throws {
        guard try context.fetch(FetchDescriptor<Trip>()).active == nil else { throw TripError.alreadyOnATrip }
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

    /// Only for that month. Nil removes it, so the month uses the average again.
    /// The first projection sets the budget up.
    func setProjection(_ cents: Int?, for month: Month) throws {
        let plans = try context.fetch(FetchDescriptor<BudgetPlan>())
        let existing = plans.first { $0.month == month.key }
        if let cents {
            if let existing {
                existing.projectedIncomeCents = cents
                existing.isShareOnly = false
            } else {
                // The month keeps the share it already had.
                let percent = Budget(incomes: [], plans: plans).spendingPercent(for: month)
                context.insert(BudgetPlan(.init(
                    month: month.key, projectedIncomeCents: cents,
                    spendingPercent: percent ?? Budget.defaultSpendingPercent
                )))
            }
        } else {
            existing?.isShareOnly = true
        }
        try save()
    }

    /// Applies from the current month, so earlier months keep the share they had.
    func setSpendingPercent(_ percent: Int, date: Date = .current) throws {
        let month = LocalDay(date).month
        let plans = try context.fetch(FetchDescriptor<BudgetPlan>())
        for plan in plans where plan.month >= month.key { plan.spendingPercent = percent }
        if !plans.contains(where: { $0.month == month.key }),
           let projection = Budget(incomes: [], plans: plans).projection(for: month) {
            context.insert(BudgetPlan(.init(
                month: month.key, projectedIncomeCents: projection.cents,
                spendingPercent: percent, isShareOnly: true
            )))
        }
        try save()
    }

    func makeBackup() throws -> Backup {
        Backup(
            expenses: try context.fetch(FetchDescriptor<Expense>(sortBy: [SortDescriptor(\.createdAt)])).map(\.record),
            incomes: try context.fetch(FetchDescriptor<MonthlyIncome>(sortBy: [SortDescriptor(\.month)])).map(\.record),
            plans: try context.fetch(FetchDescriptor<BudgetPlan>(sortBy: [SortDescriptor(\.month)])).map(\.record),
            trips: try context.fetch(FetchDescriptor<Trip>(sortBy: [SortDescriptor(\.startedAt)])).map(\.record)
        )
    }

    /// The part of a backup that isn't on this iPhone.
    func missing(in backup: Backup) throws -> Backup {
        let current = try makeBackup()
        let ids = Set(current.expenses.map(\.id))
        let incomeMonths = Set((current.incomes ?? []).map(\.month))
        let planMonths = Set((current.plans ?? []).map(\.month))
        let tripIDs = Set((current.trips ?? []).map(\.id))
        return Backup(
            expenses: backup.expenses.filter { !ids.contains($0.id) },
            incomes: (backup.incomes ?? []).filter { !incomeMonths.contains($0.month) },
            plans: (backup.plans ?? []).filter { !planMonths.contains($0.month) },
            trips: (backup.trips ?? []).filter { !tripIDs.contains($0.id) }
        )
    }

    /// Adds what isn't here yet and returns it. Existing entries are left alone,
    /// so restoring twice never duplicates or loses any.
    @discardableResult
    func restore(_ backup: Backup) throws -> Backup {
        let missing = try self.missing(in: backup)
        let isOnATrip = try context.fetch(FetchDescriptor<Trip>()).active != nil
        missing.expenses.forEach { context.insert(Expense(record: $0)) }
        missing.incomes?.forEach { context.insert(MonthlyIncome($0)) }
        missing.plans?.forEach { context.insert(BudgetPlan($0)) }
        for record in missing.trips ?? [] {
            let trip = Trip(record: record)
            // Only one can be on, and the one already here stays on.
            if trip.isActive, isOnATrip {
                trip.endDay = backup.expenses.filter { $0.tripID == record.id }.map(\.day).max() ?? record.startDay
            }
            context.insert(trip)
        }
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

enum TripError: Error {
    case alreadyOnATrip, currencyInUse, hasExpenses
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
            for: Expense.self, MonthlyIncome.self, BudgetPlan.self, Trip.self,
            configurations: configuration
        )
        container.mainContext.autosaveEnabled = false
        return container
    }
}
