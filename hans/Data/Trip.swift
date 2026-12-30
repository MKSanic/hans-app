import Foundation
import SwiftData

/// A period of travel. Its expenses point to it and stay out of the weekly budget.
@Model
final class Trip {
    @Attribute(.unique) private(set) var id: UUID
    var name: String
    private var currencyCode: String
    /// For new expenses. Each expense keeps the rate it was recorded at.
    private var rateValue: Int
    private(set) var startedAt: Date
    private(set) var startDay: Int
    /// Nil while the trip is on.
    var endDay: Int?

    var isActive: Bool { endDay == nil }

    var currency: Currency {
        get { Currency(code: currencyCode) }
        set { currencyCode = newValue.code }
    }

    var rate: ExchangeRate {
        get { ExchangeRate(tenThousandths: rateValue) }
        set { rateValue = newValue.tenThousandths }
    }

    init(name: String, currency: Currency, rate: ExchangeRate, date: Date) {
        id = UUID()
        self.name = name
        currencyCode = currency.code
        rateValue = rate.tenThousandths
        startedAt = date
        startDay = LocalDay(date).key
    }

    init(record: Backup.TripRecord) {
        id = record.id
        name = record.name
        currencyCode = record.currency
        rateValue = record.rate
        startedAt = record.startedAt
        startDay = record.startDay
        endDay = record.endDay
    }

    var record: Backup.TripRecord {
        .init(
            id: id, name: name, currency: currencyCode, rate: rateValue,
            startedAt: startedAt, startDay: startDay, endDay: endDay
        )
    }
}

extension Sequence where Element == Trip {
    /// Only one trip can be on at a time.
    var active: Trip? { first(where: \.isActive) }
}
