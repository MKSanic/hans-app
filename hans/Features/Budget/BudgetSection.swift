import SwiftData
import SwiftUI

/// This week's budget, and the income it comes from.
struct BudgetSection: View {
    let today: LocalDay

    @Environment(\.modelContext) private var context
    @Query private var expenses: [Expense]
    @Query private var incomes: [MonthlyIncome]
    @Query private var plans: [BudgetPlan]

    /// Nil shows the current month.
    @State private var chosenMonth: Month?
    @State private var sheet: IncomeSheet.Target?
    @State private var saveFailed = false

    var body: some View {
        let budget = Budget(incomes: incomes, plans: plans)
        VStack(alignment: .leading, spacing: 24) {
            if let week = budget.week(containing: today), let plan = budget.plan(for: today.month) {
                section("This week", detail: "\(week.days[0].shortTitle) \u{2013} \(week.days[6].shortTitle)") {
                    summary(week)
                }
                section("Income") { income(budget, plan) }
            } else {
                section("Weekly budget") { setUp }
            }
        }
        .sheet(item: $sheet) { IncomeSheet(target: $0) }
        .alert("Couldn't save", isPresented: $saveFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Nothing was changed. Please try again.")
        }
    }

    private var setUp: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Enter the income you expect each month. hans sets aside \(Budget.defaultSpendingPercent)% of it for spending and splits that into a weekly budget. You can change the share afterwards.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Button {
                sheet = .projected(cents: nil, percent: Budget.defaultSpendingPercent)
            } label: {
                Text("Set up budget")
                    // White is unreadable on the pale dark-mode accent.
                    .foregroundStyle(Theme.background)
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 36)
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(.vertical, 16)
    }

    private func summary(_ week: Budget.Week) -> some View {
        let days = Set(week.days.map(\.key))
        let spent = expenses.usual.filter { days.contains($0.day) }.totalCents
        let left = week.budgetCents - spent
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(Money.format(cents: abs(left)))
                    .font(.system(size: 40, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .accessibilityIdentifier("budget-left")
                Text(left < 0 ? "over budget" : "left")
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("budget-state")
            }
            ProgressView(value: Double(min(spent, week.budgetCents)), total: Double(max(week.budgetCents, 1)))
                .accessibilityHidden(true)
            HStack {
                Text("\(Money.format(cents: spent)) spent")
                    .accessibilityIdentifier("budget-spent")
                Spacer()
                Text("\(Money.format(cents: week.budgetCents)) budget")
                    .accessibilityIdentifier("budget-total")
            }
            .font(.subheadline)
            .monospacedDigit()
            if !week.projectedMonths.isEmpty {
                Text("Uses your projected income for \(week.projectedMonths.map(\.name).joined(separator: " and ")).")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("budget-projected")
            }
        }
        .padding(.vertical, 16)
    }

    private func income(_ budget: Budget, _ plan: Budget.Plan) -> some View {
        let month = chosenMonth ?? today.month
        let received = budget.income(for: month)
        return VStack(spacing: 0) {
            HStack {
                monthButton("Previous month", "chevron.left", to: month.previous)
                Text(month.title)
                    .fontWeight(.medium)
                    .frame(maxWidth: .infinity)
                    .accessibilityIdentifier("income-month")
                // Next month's pay can arrive early, but nothing is known beyond that.
                monthButton("Next month", "chevron.right", to: month.next)
                    .disabled(month.key > today.month.key)
            }
            .frame(minHeight: 52)
            Divider()
            amountRow("Received", received.map(Money.format) ?? "Not entered", id: "income-received") {
                sheet = .month(month, cents: received)
            }
            Divider()
            amountRow("Projected each month", Money.format(cents: plan.projectedIncomeCents), id: "income-projected") {
                sheet = .projected(cents: plan.projectedIncomeCents, percent: plan.spendingPercent)
            }
            Divider()
            Stepper(
                "\(plan.spendingPercent)% for spending",
                value: Binding(get: { plan.spendingPercent }, set: { setPercent($0, plan) }),
                in: 5...100,
                step: 5
            )
            .frame(minHeight: 52)
            Divider()
            Text("Changing the projection or the share only affects this month onwards.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 12)
        }
    }

    private func monthButton(_ label: String, _ symbol: String, to month: Month) -> some View {
        Button {
            chosenMonth = month == today.month ? nil : month
        } label: {
            Image(systemName: symbol)
                .frame(width: 44, height: 44)
                .contentShape(.rect)
        }
        .accessibilityLabel(label)
    }

    private func amountRow(_ title: String, _ value: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title).foregroundStyle(Color.primary)
                Spacer()
                Text(value).monospacedDigit()
            }
            .frame(minHeight: 52)
            .contentShape(.rect)
        }
        .accessibilityIdentifier(id)
    }

    private func section(_ title: String, detail: String = "", @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(.title3.bold())
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            content()
                .padding(.horizontal, 16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.surface, in: .rect(cornerRadius: Theme.cornerRadius))
                .overlay {
                    RoundedRectangle(cornerRadius: Theme.cornerRadius)
                        .strokeBorder(Theme.border)
                }
        }
    }

    private func setPercent(_ percent: Int, _ plan: Budget.Plan) {
        do {
            try ExpenseStore(context: context)
                .setPlan(projectedIncomeCents: plan.projectedIncomeCents, spendingPercent: percent)
        } catch {
            saveFailed = true
        }
    }
}
