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

    /// "Yesterday", or a date such as "Mon, 28 Dec".
    func title(today: LocalDay) -> String {
        let calendar = Calendar(identifier: .gregorian)
        if calendar.dateComponents([.day], from: noon, to: today.noon).day == 1 { return "Yesterday" }
        let style = Date.FormatStyle.dateTime.weekday(.abbreviated).day().month(.abbreviated)
        return noon.formatted(key / 10_000 == today.key / 10_000 ? style : style.year())
    }

    /// Midday, because midnight doesn't exist on some clock-change days.
    private var noon: Date {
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
