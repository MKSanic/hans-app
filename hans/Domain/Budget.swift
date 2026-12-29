/// Works out the weekly budget from monthly income. Every day gets an equal part
/// of its own month's spending money, and a week adds up its seven days.
struct Budget {
    /// What was really received in a month.
    struct Income: Codable, Equatable {
        let month: Int
        let cents: Int
    }

    /// Applies from its month until the next plan, so a change never rewrites
    /// the months before it.
    struct Plan: Codable, Equatable {
        let month: Int
        let projectedIncomeCents: Int
        let spendingPercent: Int
    }

    struct Week {
        let days: [LocalDay]
        let budgetCents: Int
        /// The months in this week that have no real income yet.
        let projectedMonths: [Month]
    }

    static let defaultSpendingPercent = 50

    private let incomes: [Int: Int]
    private let plans: [Plan]

    init(incomes: [Income], plans: [Plan]) {
        self.incomes = Dictionary(incomes.map { ($0.month, $0.cents) }, uniquingKeysWith: { first, _ in first })
        self.plans = plans.sorted { $0.month < $1.month }
    }

    func income(for month: Month) -> Int? {
        incomes[month.key]
    }

    /// Months before the first plan use that plan.
    func plan(for month: Month) -> Plan? {
        plans.last { $0.month <= month.key } ?? plans.first
    }

    /// Nil until the budget is set up.
    func week(containing day: LocalDay) -> Week? {
        let days = day.week
        let shares = days.compactMap(share)
        guard shares.count == days.count else { return nil }
        var projected: [Month] = []
        for month in days.map(\.month) where income(for: month) == nil && !projected.contains(month) {
            projected.append(month)
        }
        return Week(days: days, budgetCents: shares.reduce(0, +), projectedMonths: projected)
    }

    /// The days with spending on which the week's running total was over its
    /// budget. Takes and returns `LocalDay` keys.
    func overBudgetDays(totals: [Int: Int]) -> Set<Int> {
        var result: Set<Int> = []
        for monday in Set(totals.keys.map { LocalDay(key: $0).week[0] }) {
            guard let week = week(containing: monday) else { continue }
            var spent = 0
            for day in week.days {
                guard let total = totals[day.key] else { continue }
                spent += total
                if spent > week.budgetCents { result.insert(day.key) }
            }
        }
        return result
    }

    /// Whole cents, spread so that a month's days add up to exactly its total.
    private func share(on day: LocalDay) -> Int? {
        guard let plan = plan(for: day.month) else { return nil }
        let income = income(for: day.month) ?? plan.projectedIncomeCents
        let total = income * plan.spendingPercent / 100
        let count = day.month.dayCount
        return total * day.dayOfMonth / count - total * (day.dayOfMonth - 1) / count
    }
}
