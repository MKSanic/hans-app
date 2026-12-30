import Foundation

/// A calendar date in the user's time zone. The key reads as a date, such as
/// 20261229, so a stored day never shifts if the time zone changes later.
struct LocalDay: Hashable {
    let key: Int

    init(_ date: Date = .current, timeZone: TimeZone = .autoupdatingCurrent) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        key = parts.year! * 10_000 + parts.month! * 100 + parts.day!
    }

    init(key: Int) {
        self.key = key
    }

    var month: Month { Month(key: key / 100) }
    var dayOfMonth: Int { key % 100 }

    /// The seven days, Monday to Sunday, of the week this day is in.
    var week: [LocalDay] {
        let weekday = Calendar(identifier: .gregorian).component(.weekday, from: noon) // Sunday is 1
        let monday = adding(days: -((weekday + 5) % 7))
        return (0..<7).map(monday.adding)
    }

    func adding(days: Int) -> LocalDay {
        LocalDay(Calendar(identifier: .gregorian).date(byAdding: .day, value: days, to: noon)!)
    }

    /// Negative if the other day is earlier.
    func days(until other: LocalDay) -> Int {
        Calendar(identifier: .gregorian).dateComponents([.day], from: noon, to: other.noon).day!
    }

    /// "28 Dec"
    var shortTitle: String { noon.formatted(.dateTime.day().month(.abbreviated)) }

    /// The week this day is in, such as "21 Dec \u{2013} 27 Dec".
    var weekTitle: String { "\(week[0].shortTitle) \u{2013} \(week[6].shortTitle)" }

    /// "Yesterday", or a date such as "Mon, 28 Dec".
    func title(today: LocalDay) -> String {
        let calendar = Calendar(identifier: .gregorian)
        if calendar.dateComponents([.day], from: noon, to: today.noon).day == 1 { return "Yesterday" }
        let style = Date.FormatStyle.dateTime.weekday(.abbreviated).day().month(.abbreviated)
        return noon.formatted(key / 10_000 == today.key / 10_000 ? style : style.year())
    }

    /// Midday, because midnight doesn't exist on some clock-change days.
    var noon: Date {
        let parts = DateComponents(year: key / 10_000, month: key / 100 % 100, day: key % 100, hour: 12)
        return Calendar(identifier: .gregorian).date(from: parts)!
    }

    static func isValid(key: Int) -> Bool {
        DateComponents(
            calendar: Calendar(identifier: .gregorian),
            year: key / 10_000,
            month: key / 100 % 100,
            day: key % 100
        ).isValidDate
    }
}
