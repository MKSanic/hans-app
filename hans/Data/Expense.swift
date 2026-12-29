import Foundation
import SwiftData

@Model
final class Expense {
    @Attribute(.unique) private(set) var id: UUID
    var cents: Int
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

    init(cents: Int, category: ExpenseCategory, date: Date, timeZone: TimeZone) {
        id = UUID()
        self.cents = cents
        categoryID = category.rawValue
        day = LocalDay(date, timeZone: timeZone).key
        createdAt = date
        timeZoneID = timeZone.identifier
    }

    init(record: Backup.Record) {
        id = record.id
        cents = record.cents
        categoryID = record.category.rawValue
        day = record.day
        createdAt = record.createdAt
        timeZoneID = record.timeZoneID
    }

    var record: Backup.Record {
        .init(id: id, cents: cents, category: category, day: day, createdAt: createdAt, timeZoneID: timeZoneID)
    }
}

extension Sequence where Element == Expense {
    var totalCents: Int { reduce(0) { $0 + $1.cents } }
}
