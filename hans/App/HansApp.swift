import SwiftData
import SwiftUI

@main
struct HansApp: App {
    private let container: ModelContainer?

    init() {
        container = try? ExpenseStore.makeContainer()
    }

    var body: some Scene {
        WindowGroup {
            if let container {
                RootView()
                    .modelContainer(container)
            } else {
                // Never fall back to a temporary store: entries would be lost.
                ContentUnavailableView(
                    "Couldn't open your expenses",
                    systemImage: "exclamationmark.triangle",
                    description: Text("Close hans and open it again. Don't delete the app, because that also deletes its data.")
                )
            }
        }
    }
}
