import SwiftUI

/// What a coloured amount is measured against.
enum PaceScope {
    /// The week up to and including this day.
    case week(LocalDay, today: LocalDay)
    case trip(String)
}

/// An amount in the colour of its budget's pace. A tap explains the colours.
/// Without a budget it is plain text.
struct PaceAmount: View {
    let cents: Int
    let spending: Spending?
    let scope: PaceScope
    var font: Font = .title3.bold()
    let id: String

    @State private var isExplaining = false

    var body: some View {
        if let spending {
            Button { isExplaining = true } label: {
                amount
                    .foregroundStyle(spending.pace.color)
                    // A larger area to tap, without moving anything.
                    .padding(8)
                    .contentShape(.rect)
                    .padding(-8)
            }
            .buttonStyle(PressableStyle())
            .accessibilityValue(spending.pace.description(for: scope))
            .accessibilityHint("Explains the colours")
            .accessibilityIdentifier(id)
            .popover(isPresented: $isExplaining) {
                PaceLegend(spending: spending, scope: scope)
                    .presentationCompactAdaptation(.popover)
            }
        } else {
            amount
                .foregroundStyle(Color.primary)
                .accessibilityIdentifier(id)
        }
    }

    private var amount: some View {
        Text(Money.format(cents: cents))
            .font(font)
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.5)
    }
}

/// How much of the budget is spent, with a line where the days so far end.
struct PaceBar: View {
    let spending: Spending

    private let height: CGFloat = 8

    var body: some View {
        GeometryReader { space in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.border)
                if spending.spentFraction > 0 {
                    Capsule()
                        .fill(spending.pace.color)
                        .frame(width: max(height, space.size.width * spending.spentFraction))
                }
                if let days = spending.daysFraction {
                    Capsule()
                        .fill(Color.primary)
                        .frame(width: 3, height: height + 8)
                        .offset(x: (space.size.width - 3) * days)
                }
            }
            .frame(height: height)
            .frame(maxHeight: .infinity)
        }
        .frame(height: height + 8)
        .accessibilityHidden(true)
    }
}

/// The five colours, when each applies, and what that comes to in dollars.
private struct PaceLegend: View {
    let spending: Spending
    let scope: PaceScope

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.bold())
                Text("\(Money.format(cents: spending.spentCents)) spent of \(Money.format(cents: spending.budgetCents))")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            // Beside an amount on the right there can be too little room, so the
            // whole table gets smaller rather than cutting a line off.
            ViewThatFits(in: .horizontal) {
                table(.footnote)
                table(.caption)
                table(.caption2).minimumScaleFactor(0.6)
            }
        }
        .padding(16)
        .presentationBackground(Theme.surface)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("pace-legend")
    }

    private func table(_ font: Font) -> some View {
        Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 6) {
            row(font, .onTrack, spending.budgetSoFarCents == nil ? "Within budget" : "Within the days so far",
                upTo(spending.budgetSoFarCents ?? spending.budgetCents))
            row(font, .ahead, spending.budgetSoFarCents == nil ? "Needs a planned last day" : "Ahead of the days so far",
                canBeAhead ? upTo(spending.budgetCents) : "\u{2013}")
            row(font, .over, "Over budget", upTo(spending.oneAndAHalfCents))
            row(font, .farOver, "Over 1.5\u{00D7} budget", upTo(spending.doubleCents))
            row(font, .doubleOver, "Over 2\u{00D7} budget", "above \(Money.format(cents: spending.doubleCents))")
        }
    }

    private var title: String {
        switch scope {
        case .week(let day, let today): day == today ? "This week so far" : "Week up to \(day.shortTitle)"
        case .trip(let name): name
        }
    }

    /// On the last day, the days so far are the whole budget.
    private var canBeAhead: Bool {
        spending.budgetSoFarCents.map { $0 < spending.budgetCents } ?? false
    }

    private func upTo(_ cents: Int) -> String { "up to \(Money.format(cents: cents))" }

    private func row(_ font: Font, _ pace: Spending.Pace, _ condition: String, _ limit: String) -> some View {
        GridRow {
            Circle().fill(pace.color).frame(width: 10, height: 10)
            Text(condition)
            Text(limit)
                .monospacedDigit()
                .gridColumnAlignment(.trailing)
        }
        .font(font.weight(pace == spending.pace ? .bold : .regular))
        .lineLimit(1)
    }
}

extension Spending.Pace {
    var color: Color {
        switch self {
        case .onTrack: Theme.onTrack
        case .ahead: Theme.ahead
        case .over: Theme.over
        case .farOver: Theme.farOver
        case .doubleOver: Theme.doubleOver
        }
    }

    /// Read out by VoiceOver, which can't show the colour.
    func description(for scope: PaceScope) -> String {
        switch (scope, self) {
        case (.week, .onTrack): "On track this week"
        case (.week, .ahead): "Ahead of this week's budget"
        case (.week, .over): "Over the weekly budget"
        case (.week, .farOver): "Over 1.5 times the weekly budget"
        case (.week, .doubleOver): "Over twice the weekly budget"
        case (.trip, .onTrack): "On track for this trip"
        case (.trip, .ahead): "Ahead of this trip's budget"
        case (.trip, .over): "Over the trip's budget"
        case (.trip, .farOver): "Over 1.5 times the trip's budget"
        case (.trip, .doubleOver): "Over twice the trip's budget"
        }
    }
}
