import SwiftData
import SwiftUI

/// Today's expenses, then earlier days, newest first. Older ones show on request.
struct ExpenseHistory: View {
    let today: LocalDay
    let onSelect: (Expense) -> Void

    @Query(sort: \Expense.createdAt, order: .reverse) private var expenses: [Expense]
    @Query private var incomes: [MonthlyIncome]
    @Query private var plans: [BudgetPlan]
    @Query private var trips: [Trip]

    /// How many days older than the recent ones to show.
    @State private var extraDays = 0

    var body: some View {
        let days = Dictionary(grouping: expenses, by: \.day)
        let budget = Budget(incomes: incomes, plans: plans)
        let totals = days.mapValues(\.usual.totalCents)
        let currencies = Dictionary(uniqueKeysWithValues: trips.map { ($0.id, $0.currency) })
        let todays = days[today.key] ?? []
        let earlier = RecordedDays(keys: days.keys, today: today, extraDays: extraDays)
        VStack(alignment: .leading, spacing: 28) {
            DaySection(
                title: "Today",
                totalID: "today-total",
                expenses: todays,
                currencies: currencies,
                spending: budget.spending(on: today, totals: totals),
                scope: .week(today, today: today),
                onSelect: onSelect
            )
                .sensoryFeedback(trigger: todays.count) { old, new in
                    new > old ? .success : nil
                }

            LazyVStack(alignment: .leading, spacing: 28) {
                ForEach(earlier.shown, id: \.day) { item in
                    if item.startsWeek { WeekLine(day: item.day) }
                    DaySection(
                        title: item.day.title(today: today),
                        totalID: "total-\(item.day.key)",
                        expenses: days[item.day.key] ?? [],
                        currencies: currencies,
                        spending: budget.spending(on: item.day, totals: totals),
                        scope: .week(item.day, today: today),
                        onSelect: onSelect
                    )
                }
            }

            if earlier.hasMore {
                Button("Show more") { extraDays += RecordedDays.step }
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
        }
    }
}

/// Separates the week above from the one this day is in.
private struct WeekLine: View {
    let day: LocalDay

    var body: some View {
        HStack(spacing: 12) {
            line
            Text(day.weekTitle)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
                .fixedSize()
                .accessibilityLabel("Week of \(day.weekTitle)")
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("week-\(day.week[0].key)")
            line
        }
    }

    private var line: some View {
        Color.secondary.frame(height: 1.5)
    }
}

/// One day's usual total and all of its expenses, including any on a trip.
private struct DaySection: View {
    let title: String
    let totalID: String
    let expenses: [Expense]
    /// By trip.
    let currencies: [UUID: Currency]
    let spending: Spending?
    let scope: PaceScope
    let onSelect: (Expense) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(.title3.bold())
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                PaceAmount(cents: expenses.usual.totalCents, spending: spending, scope: scope, id: totalID)
            }

            if expenses.isEmpty {
                Text("Nothing recorded yet")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                list
            }
        }
    }

    private var list: some View {
        VStack(spacing: 0) {
            ForEach(expenses) { expense in
                if expense.id != expenses.first?.id {
                    Divider().padding(.leading, 56)
                }
                row(expense)
            }
        }
        .background(Theme.surface, in: .rect(cornerRadius: Theme.cornerRadius))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.cornerRadius)
                .strokeBorder(Theme.border)
        }
    }

    private func row(_ expense: Expense) -> some View {
        let amount = Money.format(cents: expense.cents)
        let currency = expense.tripID.flatMap { currencies[$0] }
        let local = expense.local.flatMap { price in currency?.format(price.amount) }
        let trip = expense.tripID == nil ? "" : "Trip"
        let time = expense.createdAt.formatted(date: .omitted, time: .shortened)
        return Button {
            onSelect(expense)
        } label: {
            HStack(spacing: 12) {
                Image(systemName: expense.category.symbolName)
                    .foregroundStyle(Theme.accent)
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(expense.category.name)
                            .foregroundStyle(.primary)
                        if expense.tripID != nil {
                            Image(systemName: "airplane")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    if !expense.details.isEmpty {
                        Text(expense.details)
                            .font(.subheadline)
                            .foregroundStyle(.primary)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                    }
                    Text(time)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text(local ?? amount)
                        .fontWeight(.medium)
                        .foregroundStyle(.primary)
                    if local != nil {
                        Text(amount)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                .monospacedDigit()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .frame(minHeight: 60)
            .contentShape(.rect)
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(
            [expense.category.name, trip, expense.details, local ?? "", amount, time]
                .filter { !$0.isEmpty }
                .joined(separator: ", ")
        )
        .accessibilityHint("Edits this expense")
        .accessibilityIdentifier("expense-\(expense.category.rawValue)")
    }
}
