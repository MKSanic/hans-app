import SwiftData
import SwiftUI

/// Adds an expense, or edits or deletes an existing one.
struct AmountSheet: View {
    struct Target: Identifiable {
        let id = UUID()
        let expense: Expense?
        let category: ExpenseCategory
        /// The trip the expense is on or could be put on.
        let trip: Trip?

        init(adding category: ExpenseCategory, trip: Trip?) {
            expense = nil
            self.category = category
            self.trip = trip
        }

        init(editing expense: Expense, trip: Trip?) {
            self.expense = expense
            category = expense.category
            self.trip = trip
        }
    }

    private let expense: Expense?
    private let trip: Trip?
    /// An expense keeps the rate it was recorded at.
    private let rate: ExchangeRate?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var category: ExpenseCategory
    @State private var entry: AmountEntry
    @State private var isOnTrip: Bool
    /// What was entered before switching to usual spending.
    @State private var tripEntry: AmountEntry?
    @State private var details: String
    @FocusState private var isTypingDetails: Bool
    @State private var isFinished = false
    @State private var isConfirmingDelete = false
    @State private var saveFailed = false

    init(target: Target) {
        let expense = target.expense
        let trip = target.trip
        self.expense = expense
        self.trip = trip
        rate = expense?.local?.rate ?? trip?.rate
        _category = State(initialValue: target.category)
        _details = State(initialValue: expense?.details ?? "")
        _isOnTrip = State(initialValue: expense.map { $0.tripID != nil } ?? (trip != nil))
        let entry = if let trip, let local = expense?.local {
            AmountEntry(cents: local.amount, currency: trip.currency)
        } else if let expense {
            AmountEntry(cents: expense.cents)
        } else {
            AmountEntry(currency: trip?.currency ?? .sgd)
        }
        _entry = State(initialValue: entry)
    }

    var body: some View {
        VStack(spacing: 20) {
            header

            VStack(spacing: 4) {
                if let trip {
                    tripControls(trip)
                } else {
                    Text("Enter an amount")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Text(entry.formatted)
                    .font(.system(size: 56, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .accessibilityIdentifier("amount")
                if trip != nil {
                    Text(explanation)
                        .font(.subheadline)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .accessibilityIdentifier("amount-note")
                }
            }

            TextField("Add details (optional)", text: $details)
                .focused($isTypingDetails)
                .submitLabel(.done)
                .padding(.horizontal, 16)
                .frame(minHeight: 48)
                .background(Theme.surface, in: .rect(cornerRadius: 12))
                .accessibilityIdentifier("details")

            // The phone's keyboard needs the room while details are typed.
            if !isTypingDetails { Keypad(entry: $entry) }

            VStack(spacing: 8) {
                Button(action: save) {
                    Text(expense == nil ? "Add expense" : "Save changes")
                        // White is unreadable on the pale dark-mode accent.
                        .foregroundStyle(canSave ? Theme.background : Color.secondary)
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 36)
                }
                .buttonStyle(.borderedProminent)
                .disabled(!canSave || isFinished)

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
        .presentationDetents([.height((expense == nil ? 593 : 643) + (trip == nil ? 0 : 50))])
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

    /// Nil when paid in SGD.
    private var local: LocalPrice? {
        guard entry.currency != .sgd, let rate else { return nil }
        return LocalPrice(amount: entry.cents, rate: rate)
    }

    /// The value in SGD, which is what totals use.
    private var cents: Int { local?.rate.cents(for: entry.cents, in: entry.currency) ?? entry.cents }
    private var canSave: Bool { (1...AmountEntry.maximumCents).contains(cents) }

    /// The line under the amount while a trip is on.
    private var explanation: String {
        if !isOnTrip { return "Counts towards your weekly budget" }
        guard let local else { return "Paid in Singapore dollars" }
        if cents > AmountEntry.maximumCents { return "Too large to record" }
        return "\(Money.format(cents: cents)) at \(local.rate.description(in: entry.currency))"
    }

    /// One tap each, for the expenses that differ from the rest of the trip.
    private func tripControls(_ trip: Trip) -> some View {
        HStack(spacing: 8) {
            chip(entry.currency.code, symbol: "arrow.left.arrow.right") {
                // The digits stay: the number was right, the currency wasn't.
                let other = entry.currency == .sgd ? trip.currency : .sgd
                entry = AmountEntry(cents: min(entry.cents, other.maximumAmount), currency: other)
            }
            .disabled(!isOnTrip)
            .accessibilityLabel("Currency, \(entry.currency.name)")
            .accessibilityIdentifier("switch-currency")

            chip(isOnTrip ? trip.name : "Usual spending", symbol: isOnTrip ? "airplane" : "house") {
                setOnTrip(!isOnTrip)
            }
            .accessibilityHint(isOnTrip ? "Counts it as usual spending" : "Puts it on the trip")
            .accessibilityIdentifier("switch-trip")
        }
    }

    private func chip(_ title: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .font(.subheadline.weight(.medium))
                .lineLimit(1)
                .padding(.horizontal, 12)
                .frame(minHeight: 32)
                .background(Theme.surface, in: .capsule)
                .overlay { Capsule().strokeBorder(Theme.border) }
                .frame(minHeight: 44)
                .contentShape(.rect)
        }
    }

    /// Usual spending is always in SGD, so the value is kept and the trip's
    /// amount comes back if this was a slip.
    private func setOnTrip(_ onTrip: Bool) {
        if onTrip {
            if let tripEntry, usualEntry(for: tripEntry).cents == entry.cents { entry = tripEntry }
            tripEntry = nil
        } else {
            tripEntry = entry
            entry = usualEntry(for: entry)
        }
        isOnTrip = onTrip
    }

    private func usualEntry(for entry: AmountEntry) -> AmountEntry {
        guard entry.currency != .sgd, let rate else { return entry }
        return AmountEntry(cents: min(rate.cents(for: entry.cents, in: entry.currency), AmountEntry.maximumCents))
    }

    private func save() {
        let details = details.trimmingCharacters(in: .whitespacesAndNewlines)
        let tripID = isOnTrip ? trip?.id : nil
        finish { store in
            if let expense {
                try store.update(
                    expense, cents: cents, category: category, details: details, tripID: tripID, local: local
                )
            } else {
                try store.add(cents: cents, category: category, details: details, tripID: tripID, local: local)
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
}

#Preview {
    AmountSheet(target: .init(adding: .food, trip: nil))
        .modelContainer(for: [Expense.self, MonthlyIncome.self, BudgetPlan.self, Trip.self], inMemory: true)
}
