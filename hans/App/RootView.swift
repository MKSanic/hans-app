import SwiftData
import SwiftUI

/// Bottom navigation. Record is first, so the app always launches into it.
struct RootView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(DailyBackup.Key.failed, store: .hans) private var backupFailed = false

    var body: some View {
        TabView {
            RecordView()
                .tabItem { Label("Record", systemImage: "square.and.pencil") }

            OverviewView()
                .tabItem { Label("Overview", systemImage: "rectangle.grid.1x2") }
                .badge(backupFailed ? Text("!") : nil)
        }
        .tint(Theme.accent)
        .onChange(of: scenePhase, initial: true) {
            guard scenePhase == .active else { return }
            Task { await DailyBackup().runIfDue(ExpenseStore(context: context)) }
        }
    }
}

#Preview {
    RootView()
        .modelContainer(for: Expense.self, inMemory: true)
}
