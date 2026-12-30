/// Works out the weekly budget from monthly income. Every day gets an equal part
/// of its own month's spending money, and a week adds up its seven days.
struct Budget {
    /// What was really received in a month.
    struct Income: Codable, Equatable {
        let month: Int
        let cents: Int
    }

    /// The projected income for its own month, and the spending share from that
    /// month until the next plan. A change never rewrites the months before it.
    struct Plan: Codable, Equatable {
        let month: Int
        let projectedIncomeCents: Int
        let spendingPercent: Int
        /// True if only the share was set, so the month has no projection of its
        /// own. Plans made before 0.7.0 all have one.
        var isShareOnly: Bool?
    }

    /// What a month is expected to bring in until its real income is entered.
    struct Projection: Equatable {
        enum Source: Equatable {
            /// Typed in for that month.
            case entered
            /// The mean of what was received in these months, oldest first.
            case average(of: [Month])
            /// Nothing to average, so the last projection typed in.
            case carried
        }

        let cents: Int
        let source: Source
    }

    struct Week {
        let days: [LocalDay]
        /// Each day's part of the budget, in the same order as `days`.
        let shares: [Int]
        var budgetCents: Int { shares.reduce(0, +) }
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

    /// Months before the first plan use that plan's share. Nil until the budget
    /// is set up.
    func spendingPercent(for month: Month) -> Int? {
        (plans.last { $0.month <= month.key } ?? plans.first)?.spendingPercent
    }

    /// Nil until the budget is set up.
    func projection(for month: Month) -> Projection? {
        let entered = plans.filter { $0.isShareOnly != true }
        if let plan = entered.last(where: { $0.month == month.key }) {
            return .init(cents: plan.projectedIncomeCents, source: .entered)
        }
        guard let last = entered.last(where: { $0.month < month.key }) ?? entered.first ?? plans.first
        else { return nil }
        return average(before: month) ?? .init(cents: last.projectedIncomeCents, source: .carried)
    }

    /// The mean received in the three months before, to the nearest cent. Months
    /// without a received income are left out. Nil if none has one.
    func average(before month: Month) -> Projection? {
        let months = [month.previous.previous.previous, month.previous.previous, month.previous]
            .filter { income(for: $0) != nil }
        guard !months.isEmpty else { return nil }
        let total = months.compactMap { income(for: $0) }.reduce(0, +)
        return .init(cents: (total * 2 + months.count) / (months.count * 2), source: .average(of: months))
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

    /// The week's spending up to and including a day, against the budget for those
    /// days. Totals are by `LocalDay` key. Nil until the budget is set up.
    func spending(on day: LocalDay, totals: [Int: Int]) -> Spending? {
        guard let week = week(containing: day) else { return nil }
        var spent = 0
        var budgetSoFar = 0
        for (weekDay, share) in zip(week.days, week.shares) where weekDay.key <= day.key {
            spent += totals[weekDay.key] ?? 0
            budgetSoFar += share
        }
        return Spending(spentCents: spent, budgetSoFarCents: budgetSoFar, budgetCents: week.budgetCents)
    }

    /// Whole cents, spread so that a month's days add up to exactly its total.
    private func share(on day: LocalDay) -> Int? {
        guard let percent = spendingPercent(for: day.month),
              let income = income(for: day.month) ?? projection(for: day.month)?.cents
        else { return nil }
        let total = income * percent / 100
        let count = day.month.dayCount
        return total * day.dayOfMonth / count - total * (day.dayOfMonth - 1) / count
    }
}
