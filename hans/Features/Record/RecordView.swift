import SwiftUI

struct RecordView: View {
    @Environment(\.scenePhase) private var scenePhase
    @State private var sheet: AmountSheet.Target?
    @State private var today = LocalDay()

    private let spacing: CGFloat = 12

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                Text("hans")
                    .font(.title2.bold())
                    .foregroundStyle(Theme.accent)

                Text("What did you spend on?")
                    .font(.title.bold())
                    .accessibilityAddTraits(.isHeader)

                categoryGrid

                ExpenseHistory(today: today) { sheet = .init(editing: $0) }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Theme.background)
        .safeAreaInset(edge: .top, spacing: 0) {
            // Keeps scrolled content from showing behind the clock.
            Color.clear.frame(height: 0).background(Theme.background)
        }
        .sheet(item: $sheet, onDismiss: refreshToday) { target in
            AmountSheet(target: target)
        }
        .onChange(of: scenePhase) { refreshToday() }
        .onReceive(
            NotificationCenter.default.publisher(for: .NSCalendarDayChanged)
                .receive(on: DispatchQueue.main)
        ) { _ in refreshToday() }
    }

    /// Moves the list on when midnight passes while the app is open or suspended.
    private func refreshToday() {
        today = LocalDay()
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
            sheet = .init(adding: category)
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
    RecordView()
        .modelContainer(for: Expense.self, inMemory: true)
}
