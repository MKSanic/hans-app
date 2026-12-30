import Foundation
import SwiftData

@Model
final class Expense {
    @Attribute(.unique) private(set) var id: UUID
    var cents: Int
    /// Optional, so empty when not filled in. The default lets expenses saved
    /// before 0.5.0 open.
    var details: String = ""
    /// The trip it belongs to. Nil for usual spending, including everything
    /// saved before 0.6.0.
    private(set) var tripID: UUID?
    /// Set together, for an expense paid in the trip's currency.
    private var localAmount: Int?
    private var localRate: Int?
    private var categoryID: String
    /// The date the expense belongs to, as a `LocalDay` key.
    private(set) var day: Int
    private(set) var createdAt: Date
    private(set) var timeZoneID: String

    /// Only valid categories are ever written, so the fallback is a safeguard.
    var category: ExpenseCategory {
        get { ExpenseCategory(rawValue: categoryID) ?? .oneOff }
        set { categoryID = newValue.rawValue }
    }

    /// What was paid in the trip's currency. `cents` holds its value in SGD.
    var local: LocalPrice? {
        guard let localAmount, let localRate else { return nil }
        return LocalPrice(amount: localAmount, rate: .init(tenThousandths: localRate))
    }

    /// Only a trip has a currency of its own, so usual spending drops `local`.
    func setTrip(_ tripID: UUID?, local: LocalPrice?) {
        self.tripID = tripID
        localAmount = tripID == nil ? nil : local?.amount
        localRate = tripID == nil ? nil : local?.rate.tenThousandths
    }

    init(cents: Int, category: ExpenseCategory, details: String, date: Date, timeZone: TimeZone) {
        id = UUID()
        self.cents = cents
        self.details = details
        categoryID = category.rawValue
        day = LocalDay(date, timeZone: timeZone).key
        createdAt = date
        timeZoneID = timeZone.identifier
    }

    init(record: Backup.Record) {
        id = record.id
        cents = record.cents
        details = record.details ?? ""
        categoryID = record.category.rawValue
        tripID = record.tripID
        localAmount = record.localAmount
        localRate = record.localRate
        day = record.day
        createdAt = record.createdAt
        timeZoneID = record.timeZoneID
    }

    var record: Backup.Record {
        .init(
            id: id, cents: cents, category: category, details: details.isEmpty ? nil : details,
            day: day, createdAt: createdAt, timeZoneID: timeZoneID,
            tripID: tripID, localAmount: localAmount, localRate: localRate
        )
    }
}

extension Sequence where Element == Expense {
    var totalCents: Int { reduce(0) { $0 + $1.cents } }

    /// What counts towards day totals and the weekly budget.
    var usual: [Expense] { filter { $0.tripID == nil } }
    var onTrips: [Expense] { filter { $0.tripID != nil } }
    func on(tripID: UUID) -> [Expense] { filter { $0.tripID == tripID } }
}
