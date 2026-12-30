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
            if let week = budget.week(containing: today),
               let spending = budget.spending(on: today, totals: totals(week)),
               let percent = budget.spendingPercent(for: today.month) {
                section("This week", detail: today.weekTitle) { summary(week, spending) }
                section("Income") { income(budget, percent) }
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
            Text("Enter the income you expect this month. hans sets aside \(Budget.defaultSpendingPercent)% of it for spending and splits that into a weekly budget. You can change the share afterwards.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Button {
                sheet = .projected(today.month, cents: nil, canUseAverage: false)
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

    /// What was spent on each day of the week, without trips.
    private func totals(_ week: Budget.Week) -> [Int: Int] {
        let days = Set(week.days.map(\.key))
        return Dictionary(grouping: expenses.usual.filter { days.contains($0.day) }, by: \.day)
            .mapValues(\.totalCents)
    }

    private func summary(_ week: Budget.Week, _ spending: Spending) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                PaceAmount(
                    cents: abs(spending.leftCents),
                    spending: spending,
                    scope: .week(today, today: today),
                    font: .system(size: 40, weight: .semibold, design: .rounded),
                    id: "budget-left"
                )
                Text(spending.leftCents < 0 ? "over budget" : "left")
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("budget-state")
            }
            PaceBar(spending: spending)
            HStack {
                Text("\(Money.format(cents: spending.spentCents)) spent")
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

    private func income(_ budget: Budget, _ percent: Int) -> some View {
        let month = chosenMonth ?? today.month
        let received = budget.income(for: month)
        let projection = budget.projection(for: month)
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
            amountRow(
                "Projected for the month",
                detail: projection.map(explanation) ?? "",
                Money.format(cents: projection?.cents ?? 0),
                id: "income-projected"
            ) {
                sheet = .projected(
                    month,
                    cents: projection?.source == .entered ? projection?.cents : nil,
                    canUseAverage: budget.average(before: month) != nil
                )
            }
            Divider()
            Stepper(
                "\(percent)% for spending",
                value: Binding(get: { percent }, set: setPercent),
                in: 5...100,
                step: 5
            )
            .frame(minHeight: 52)
            Divider()
            Text("Changing the share only affects this month onwards.")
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

    /// Where a projection comes from, if it wasn't typed in.
    private func explanation(_ projection: Budget.Projection) -> String {
        switch projection.source {
        case .entered: ""
        case .average(let months):
            months.count == 3
                ? "Average of the last 3 months"
                : "Average of \(months.map(\.name).joined(separator: " and "))"
        case .carried: "Same as your last projection"
        }
    }

    private func amountRow(
        _ title: String, detail: String = "", _ value: String, id: String, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).foregroundStyle(Color.primary)
                    if !detail.isEmpty {
                        Text(detail)
                            .font(.footnote)
                            .foregroundStyle(Color.secondary)
                    }
                }
                .multilineTextAlignment(.leading)
                Spacer()
                Text(value).monospacedDigit()
            }
            .padding(.vertical, 6)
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

    private func setPercent(_ percent: Int) {
        do {
            try ExpenseStore(context: context).setSpendingPercent(percent)
        } catch {
            saveFailed = true
        }
    }
}
