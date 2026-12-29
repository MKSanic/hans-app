import SwiftUI

/// Sections get added when the features behind them exist.
struct OverviewView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Text("Overview")
                    .font(.title.bold())
                    .accessibilityAddTraits(.isHeader)

                BackupSection()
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
    OverviewView()
        .modelContainer(for: Expense.self, inMemory: true)
}
