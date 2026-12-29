import Foundation

/// A calendar month. The key reads as a date, such as 202612.
struct Month: Hashable {
    let key: Int

    var next: Month { firstDay.adding(days: dayCount).month }
    var previous: Month { firstDay.adding(days: -1).month }

    var dayCount: Int {
        Calendar(identifier: .gregorian).range(of: .day, in: .month, for: firstDay.noon)!.count
    }

    /// "December"
    var name: String { firstDay.noon.formatted(.dateTime.month(.wide)) }

    /// "December 2026"
    var title: String { firstDay.noon.formatted(.dateTime.month(.wide).year()) }

    private var firstDay: LocalDay { LocalDay(key: key * 100 + 1) }

    static func isValid(key: Int) -> Bool {
        LocalDay.isValid(key: key * 100 + 1)
    }
}
