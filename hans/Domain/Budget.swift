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
        /// Each day's part of the budget, in the same order as `days`.
        let shares: [Int]
        var budgetCents: Int { shares.reduce(0, +) }
        /// The months in this week that have no real income yet.
        let projectedMonths: [Month]
    }

    /// How the week's spending so far compares with its budget.
    enum Pace: Equatable {
        /// Within the budget for the days so far.
        case onTrack
        /// Ahead of the days so far, but within the whole week's budget.
        case ahead
        /// Over the week's budget.
        case over
        /// More than 1.5 times the week's budget.
        case farOver
        /// More than twice the week's budget.
        case doubleOver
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
        return Week(days: days, shares: shares, projectedMonths: projected)
    }

    /// Compares the week's spending up to and including a day with the budget for
    /// those days. Totals are by `LocalDay` key. Nil until the budget is set up.
    func pace(on day: LocalDay, totals: [Int: Int]) -> Pace? {
        guard let week = week(containing: day) else { return nil }
        var spent = 0
        var budgetSoFar = 0
        for (weekDay, share) in zip(week.days, week.shares) where weekDay.key <= day.key {
            spent += totals[weekDay.key] ?? 0
            budgetSoFar += share
        }
        if spent > week.budgetCents * 2 { return .doubleOver }
        if spent * 2 > week.budgetCents * 3 { return .farOver }
        if spent > week.budgetCents { return .over }
        return spent > budgetSoFar ? .ahead : .onTrack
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
