import SwiftData
import SwiftUI

/// Sets the real or the projected income for one month.
struct IncomeSheet: View {
    enum Target: Hashable, Identifiable {
        case month(Month, cents: Int?)
        /// `cents` is nil if the month has no projection of its own.
        case projected(Month, cents: Int?, canUseAverage: Bool)

        var id: Self { self }
    }

    let target: Target

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var entry: AmountEntry
    @State private var isFinished = false
    @State private var saveFailed = false

    init(target: Target) {
        self.target = target
        switch target {
        case .month(_, let cents), .projected(_, let cents, _):
            _entry = State(initialValue: AmountEntry(cents: cents ?? 0))
        }
    }

    var body: some View {
        VStack(spacing: 20) {
            HStack {
                Text(title).font(.title3.bold())
                Spacer()
                Button("Cancel") { dismiss() }
                    .frame(minHeight: 44)
            }

            VStack(spacing: 4) {
                Text(explanation)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text(entry.formatted)
                    .font(.system(size: 56, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .accessibilityIdentifier("amount")
            }

            Keypad(entry: $entry)

            VStack(spacing: 8) {
                Button(action: save) {
                    Text("Save income")
                        // White is unreadable on the pale dark-mode accent.
                        .foregroundStyle(canSave ? Theme.background : Color.secondary)
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 36)
                }
                .buttonStyle(.borderedProminent)
                .disabled(!canSave || isFinished)

                if case .month(let month, .some) = target {
                    Button("Remove and use projected income") {
                        finish { try $0.setIncome(nil, for: month) }
                    }
                    .frame(minHeight: 44)
                    .disabled(isFinished)
                }
                if case .projected(let month, .some, canUseAverage: true) = target {
                    Button("Remove and use the average") {
                        finish { try $0.setProjection(nil, for: month) }
                    }
                    .frame(minHeight: 44)
                    .disabled(isFinished)
                }
            }
        }
        .padding(20)
        .frame(maxHeight: .infinity, alignment: .top)
        .tint(Theme.accent)
        .presentationDetents([.height(575)])
        .presentationDragIndicator(.visible)
        .presentationBackground(Theme.background)
        .sensoryFeedback(.selection, trigger: entry.cents)
        .alert("Couldn't save", isPresented: $saveFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Nothing was changed. Please try again.")
        }
    }

    private var title: String {
        switch target {
        case .month(let month, _): "\(month.title) income"
        case .projected(let month, _, _): "\(month.title) projection"
        }
    }

    private var explanation: String {
        switch target {
        case .month: "Total received this month"
        case .projected: "What you expect to receive this month"
        }
    }

    /// A month can really have no income, but a projection of nothing is a slip.
    private var canSave: Bool {
        if case .projected = target { return entry.cents > 0 }
        return true
    }

    private func save() {
        finish { store in
            switch target {
            case .month(let month, _):
                try store.setIncome(entry.cents, for: month)
            case .projected(let month, _, _):
                try store.setProjection(entry.cents, for: month)
            }
        }
    }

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
}
