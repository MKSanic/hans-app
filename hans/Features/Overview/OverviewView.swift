import SwiftUI

/// Sections get added when the features behind them exist.
struct OverviewView: View {
    let today: LocalDay

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                HStack {
                    Text("Overview")
                        .font(.title.bold())
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    RenewalLabel()
                }

                BudgetSection(today: today)

                TripSection(today: today)

                BackupSection(today: today)
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Theme.background)
        .safeAreaInset(edge: .top, spacing: 0) {
            // Keeps scrolled content from showing behind the clock.
            Color.clear.frame(height: 0).background(Theme.background)
        }
    }
}

#Preview {
    OverviewView(today: LocalDay())
        .modelContainer(for: [Expense.self, MonthlyIncome.self, BudgetPlan.self, Trip.self], inMemory: true)
}
