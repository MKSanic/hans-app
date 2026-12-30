import SwiftData
import SwiftUI

/// Bottom navigation. Record is first, so the app always launches into it.
struct RootView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(DailyBackup.Key.failed, store: .hans) private var backupFailed = false
    @State private var today = LocalDay()

    var body: some View {
        TabView {
            RecordView(today: today)
                .tabItem { Label("Record", systemImage: "square.and.pencil") }

            OverviewView(today: today)
                .tabItem { Label("Overview", systemImage: "rectangle.grid.1x2") }
                .badge(backupFailed ? Text("!") : nil)
        }
        .tint(Theme.accent)
        .onChange(of: scenePhase, initial: true) {
            today = LocalDay()
            guard scenePhase == .active else { return }
            Task { await DailyBackup().runIfDue(ExpenseStore(context: context)) }
        }
        // Moves both screens on when midnight passes while the app is open.
        .onReceive(
            NotificationCenter.default.publisher(for: .NSCalendarDayChanged)
                .receive(on: DispatchQueue.main)
        ) { _ in today = LocalDay() }
    }
}

#Preview {
    RootView()
        .modelContainer(for: [Expense.self, MonthlyIncome.self, BudgetPlan.self, Trip.self], inMemory: true)
}
