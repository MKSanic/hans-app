import SwiftData
import SwiftUI

/// Adds an expense, or edits or deletes an existing one.
struct AmountSheet: View {
    struct Target: Identifiable {
        let id = UUID()
        let expense: Expense?
        let category: ExpenseCategory
        let cents: Int

        init(adding category: ExpenseCategory) {
            expense = nil
            self.category = category
            cents = 0
        }

        init(editing expense: Expense) {
            self.expense = expense
            category = expense.category
            cents = expense.cents
        }
    }

    private let expense: Expense?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var category: ExpenseCategory
    @State private var entry: AmountEntry
    @State private var isFinished = false
    @State private var isConfirmingDelete = false
    @State private var saveFailed = false

    init(target: Target) {
        expense = target.expense
        _category = State(initialValue: target.category)
        _entry = State(initialValue: AmountEntry(cents: target.cents))
    }

    var body: some View {
        VStack(spacing: 20) {
            header

            VStack(spacing: 4) {
                Text("Enter an amount")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text(entry.formatted)
                    .font(.system(size: 56, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .accessibilityIdentifier("amount")
            }

            keypad

            VStack(spacing: 8) {
                Button(action: save) {
                    Text(expense == nil ? "Add expense" : "Save changes")
                        // White is unreadable on the pale dark-mode accent.
                        .foregroundStyle(entry.cents == 0 ? Color.secondary : Theme.background)
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 36)
                }
                .buttonStyle(.borderedProminent)
                .disabled(entry.cents == 0 || isFinished)

                if expense != nil {
                    Button("Delete expense", role: .destructive) { isConfirmingDelete = true }
                        .frame(minHeight: 44)
                        .disabled(isFinished)
                }
            }
        }
        .padding(20)
        .frame(maxHeight: .infinity, alignment: .top)
        .tint(Theme.accent)
        .presentationDetents([.height(expense == nil ? 525 : 575)])
        .presentationDragIndicator(.visible)
        .presentationBackground(Theme.background)
        .sensoryFeedback(.selection, trigger: entry.cents)
        .confirmationDialog(
            "Delete this expense?",
            isPresented: $isConfirmingDelete,
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive, action: delete)
        } message: {
            Text("This can't be undone.")
        }
        .alert("Couldn't save", isPresented: $saveFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Nothing was changed. Please try again.")
        }
    }

    private func save() {
        finish { store in
            if let expense {
                try store.update(expense, cents: entry.cents, category: category)
            } else {
                try store.add(cents: entry.cents, category: category)
            }
        }
    }

    private func delete() {
        guard let expense else { return }
        finish { try $0.delete(expense) }
    }

    /// Closes the sheet only once the change is on disk. `isFinished` stops a
    /// second tap from recording twice while the sheet slides away.
    private func finish(_ change: (ExpenseStore) throws -> Void) {
        guard !isFinished else { return }
        do {
            try change(ExpenseStore(context: context))
            isFinished = true
            dismiss()
        } catch {
            saveFailed = true
        }
    }

    private var header: some View {
        HStack {
            if expense == nil {
                Label(category.name, systemImage: category.symbolName)
                    .font(.title3.bold())
            } else {
                categoryMenu
            }
            Spacer()
            Button("Cancel") { dismiss() }
                .frame(minHeight: 44)
        }
    }

    private var categoryMenu: some View {
        Menu {
            Picker("Category", selection: $category) {
                ForEach(ExpenseCategory.allCases) { option in
                    Label(option.name, systemImage: option.symbolName).tag(option)
                }
            }
        } label: {
            HStack(spacing: 8) {
                Label(category.name, systemImage: category.symbolName)
                    .font(.title3.bold())
                Image(systemName: "chevron.up.chevron.down")
                    .font(.footnote.bold())
                    .foregroundStyle(.secondary)
            }
            .foregroundStyle(Color.primary) // plain .primary becomes the tint in a menu
            .frame(minHeight: 44)
        }
        .accessibilityLabel("Category, \(category.name)")
        .accessibilityIdentifier("category-menu")
    }

    private var keypad: some View {
        Grid(horizontalSpacing: 8, verticalSpacing: 8) {
            ForEach([1, 4, 7], id: \.self) { first in
                GridRow {
                    ForEach(first..<first + 3, id: \.self) { digitKey($0) }
                }
            }
            GridRow {
                Color.clear.frame(height: 1)
                digitKey(0)
                Button {
                    entry.deleteLast()
                } label: {
                    keyLabel(Image(systemName: "delete.left"))
                }
                .buttonStyle(PressableStyle())
                .accessibilityLabel("Delete last digit")
                .accessibilityIdentifier("key-delete")
            }
        }
    }

    private func digitKey(_ digit: Int) -> some View {
        Button {
            entry.append(digit)
        } label: {
            keyLabel(Text(String(digit)))
        }
        .buttonStyle(PressableStyle())
        .accessibilityIdentifier("key-\(digit)")
    }

    private func keyLabel(_ content: some View) -> some View {
        content
            .font(.title2.weight(.medium))
            .foregroundStyle(.primary)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(Theme.surface, in: .rect(cornerRadius: 12))
    }
}

#Preview {
    AmountSheet(target: .init(adding: .food))
        .modelContainer(for: Expense.self, inMemory: true)
}
