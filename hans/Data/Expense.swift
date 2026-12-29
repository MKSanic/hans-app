import Foundation
import SwiftData

@Model
final class Expense {
    @Attribute(.unique) private(set) var id: UUID
    var cents: Int
    /// Optional, so empty when not filled in. The default lets expenses saved
    /// before 0.5.0 open.
    var details: String = ""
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
        day = record.day
        createdAt = record.createdAt
        timeZoneID = record.timeZoneID
    }

    var record: Backup.Record {
        .init(
            id: id, cents: cents, category: category, details: details.isEmpty ? nil : details,
            day: day, createdAt: createdAt, timeZoneID: timeZoneID
        )
    }
}

extension Sequence where Element == Expense {
    var totalCents: Int { reduce(0) { $0 + $1.cents } }
}
