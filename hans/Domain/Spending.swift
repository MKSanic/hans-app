/// What has been spent from a budget, for a week or a trip.
struct Spending: Equatable {
    enum Pace: Equatable {
        /// Within the budget for the days so far.
        case onTrack
        /// Ahead of the days so far, but within the whole budget.
        case ahead
        /// Over the budget.
        case over
        /// More than 1.5 times the budget.
        case farOver
        /// More than twice the budget.
        case doubleOver
    }

    let spentCents: Int
    /// The part of the budget for the days so far, counting today as a whole
    /// day. Nil if the last day isn't known.
    let budgetSoFarCents: Int?
    let budgetCents: Int

    var pace: Pace {
        if spentCents > doubleCents { return .doubleOver }
        if spentCents > oneAndAHalfCents { return .farOver }
        if spentCents > budgetCents { return .over }
        if let budgetSoFarCents, spentCents > budgetSoFarCents { return .ahead }
        return .onTrack
    }

    var leftCents: Int { budgetCents - spentCents }
    var oneAndAHalfCents: Int { budgetCents * 3 / 2 }
    var doubleCents: Int { budgetCents * 2 }

    /// How full the bar is, from 0 to 1.
    var spentFraction: Double {
        guard budgetCents > 0 else { return spentCents > 0 ? 1 : 0 }
        return min(1, max(0, Double(spentCents) / Double(budgetCents)))
    }

    /// Where the bar's marker goes. Spending past it is ahead of the days so far.
    var daysFraction: Double? {
        guard let budgetSoFarCents, budgetCents > 0 else { return nil }
        return Double(budgetSoFarCents) / Double(budgetCents)
    }
}

extension Spending {
    /// A trip's budget is split evenly over its days when its last day is
    /// planned. Once the trip is over, all of its days have passed.
    init(
        spentCents: Int, tripBudgetCents: Int,
        startDay: LocalDay, plannedEndDay: LocalDay?, hasEnded: Bool, today: LocalDay
    ) {
        self.spentCents = spentCents
        budgetCents = tripBudgetCents
        if hasEnded {
            budgetSoFarCents = tripBudgetCents
        } else if let plannedEndDay {
            let days = max(1, startDay.days(until: plannedEndDay) + 1)
            let passed = min(days, max(1, startDay.days(until: today) + 1))
            budgetSoFarCents = tripBudgetCents * passed / days
        } else {
            budgetSoFarCents = nil
        }
    }
}
