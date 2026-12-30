/// Which days before today Record lists, newest first.
struct RecordedDays {
    struct Day: Hashable {
        let day: LocalDay
        /// The first day listed from another week than the day above it.
        let startsWeek: Bool
    }

    /// The days before today that always show.
    static let recentDays = 7
    /// How many more recorded days each "Show more" adds.
    static let step = 7

    let shown: [Day]
    let hasMore: Bool

    /// `keys` are the days that have expenses. A day after today, from a changed
    /// clock, always shows.
    init(keys: some Sequence<Int>, today: LocalDay, extraDays: Int) {
        let firstRecent = today.adding(days: -Self.recentDays).key
        let days = Set(keys).subtracting([today.key]).sorted(by: >)
        let recent = days.prefix { $0 >= firstRecent }
        let older = days.dropFirst(recent.count)
        var monday = today.week[0]
        shown = (recent + older.prefix(extraDays)).map { key in
            let day = LocalDay(key: key)
            let previous = monday
            monday = day.week[0]
            return Day(day: day, startsWeek: monday != previous)
        }
        hasMore = older.count > extraDays
    }
}
