import SwiftData

/// The real income for one month.
@Model
final class MonthlyIncome {
    @Attribute(.unique) private(set) var month: Int
    var cents: Int

    init(_ income: Budget.Income) {
        month = income.month
        cents = income.cents
    }

    var record: Budget.Income { .init(month: month, cents: cents) }
}

/// The projected income for one month, and the spending share from it onwards.
@Model
final class BudgetPlan {
    @Attribute(.unique) private(set) var month: Int
    var projectedIncomeCents: Int
    var spendingPercent: Int
    var isShareOnly: Bool = false

    init(_ plan: Budget.Plan) {
        month = plan.month
        projectedIncomeCents = plan.projectedIncomeCents
        spendingPercent = plan.spendingPercent
        isShareOnly = plan.isShareOnly == true
    }

    var record: Budget.Plan {
        .init(
            month: month, projectedIncomeCents: projectedIncomeCents, spendingPercent: spendingPercent,
            isShareOnly: isShareOnly ? true : nil
        )
    }
}

extension Budget {
    init(incomes: [MonthlyIncome], plans: [BudgetPlan]) {
        self.init(incomes: incomes.map(\.record), plans: plans.map(\.record))
    }
}
