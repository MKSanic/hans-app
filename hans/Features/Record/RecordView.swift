import SwiftData
import SwiftUI

struct RecordView: View {
    let today: LocalDay

    @Query private var trips: [Trip]
    @State private var sheet: AmountSheet.Target?
    @State private var tripSheet: TripSheet.Target?

    private let spacing: CGFloat = 12

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                HStack {
                    Text("hans")
                        .font(.title2.bold())
                        .foregroundStyle(Theme.accent)
                    Spacer()
                    tripButton
                }

                Text("What did you spend on?")
                    .font(.title.bold())
                    .accessibilityAddTraits(.isHeader)

                categoryGrid

                ExpenseHistory(today: today) { expense in
                    let own = trips.first { $0.id == expense.tripID }
                    sheet = .init(editing: expense, trip: own ?? trips.active)
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Theme.background)
        .safeAreaInset(edge: .top, spacing: 0) {
            // Keeps scrolled content from showing behind the clock.
            Color.clear.frame(height: 0).background(Theme.background)
        }
        .sheet(item: $sheet) { target in
            AmountSheet(target: target)
        }
        .sheet(item: $tripSheet) { TripSheet(target: $0) }
    }

    /// Only a small plane, until a trip is on.
    private var tripButton: some View {
        let trip = trips.active
        return Button {
            tripSheet = .init(trip)
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "airplane")
                if let trip {
                    Text("\(trip.name) \u{00B7} \(trip.currency.symbol)").lineLimit(1)
                }
            }
            .font(.subheadline.weight(.medium))
            .padding(.horizontal, trip == nil ? 0 : 12)
            .frame(minWidth: 44, minHeight: trip == nil ? 44 : 32)
            .background(trip == nil ? .clear : Theme.surface, in: .capsule)
            .overlay {
                if trip != nil { Capsule().strokeBorder(Theme.border) }
            }
            .frame(minHeight: 44)
            .contentShape(.rect)
        }
        .foregroundStyle(Theme.accent)
        // Keeps the categories where they were before trips existed.
        .padding(.vertical, -8)
        .accessibilityLabel(trip.map { "Trip, \($0.name), \($0.currency.name)" } ?? "Start a trip")
        .accessibilityIdentifier("trip-button")
    }

    /// Two columns, with the unpaired last category (Food) spanning the bottom row.
    private var categoryGrid: some View {
        let categories = ExpenseCategory.allCases
        return Grid(horizontalSpacing: spacing, verticalSpacing: spacing) {
            ForEach(Array(stride(from: 0, to: categories.count, by: 2)), id: \.self) { index in
                GridRow {
                    if index + 1 < categories.count {
                        tile(categories[index])
                        tile(categories[index + 1])
                    } else {
                        tile(categories[index])
                            .gridCellColumns(2)
                    }
                }
            }
        }
    }

    private func tile(_ category: ExpenseCategory) -> some View {
        Button {
            sheet = .init(adding: category, trip: trips.active)
        } label: {
            VStack(alignment: .leading, spacing: 12) {
                Image(systemName: category.symbolName)
                    .font(.title2)
                    .foregroundStyle(Theme.accent)
                    .frame(height: 28)
                    .accessibilityHidden(true)
                Text(category.name)
                    .font(.headline)
                    .foregroundStyle(.primary)
            }
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: 100, alignment: .leading)
            .background(Theme.surface, in: .rect(cornerRadius: Theme.cornerRadius))
            .overlay {
                RoundedRectangle(cornerRadius: Theme.cornerRadius)
                    .strokeBorder(Theme.border)
            }
        }
        .buttonStyle(PressableStyle())
        .accessibilityIdentifier("category-\(category.rawValue)")
    }
}

/// A small press-down response shared by the tiles and the keypad.
struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .opacity(configuration.isPressed ? 0.8 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

#Preview {
    RecordView(today: LocalDay())
        .modelContainer(for: [Expense.self, MonthlyIncome.self, BudgetPlan.self, Trip.self], inMemory: true)
}
