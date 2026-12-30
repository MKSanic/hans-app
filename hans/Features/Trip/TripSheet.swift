import SwiftData
import SwiftUI

/// Starts a trip, or changes, ends or resumes an existing one.
struct TripSheet: View {
    struct Target: Identifiable {
        let id = UUID()
        let trip: Trip?
        /// A copy to show, because a deleted trip can't be read while the sheet
        /// slides away.
        let record: Backup.TripRecord?

        /// Nil starts a new trip.
        init(_ trip: Trip?) {
            self.trip = trip
            record = trip?.record
        }
    }

    private let trip: Trip?
    private let record: Backup.TripRecord?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query private var expenses: [Expense]
    @Query private var trips: [Trip]
    @State private var name: String
    @State private var currency: Currency?
    @State private var rateText: String
    @State private var isFinished = false
    @State private var saveFailed = false

    init(target: Target) {
        trip = target.trip
        let record = target.record
        self.record = record
        _name = State(initialValue: record?.name ?? "")
        _currency = State(initialValue: record.map { Currency(code: $0.currency) })
        _rateText = State(initialValue: record.map { ExchangeRate(tenThousandths: $0.rate).text } ?? "")
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                HStack {
                    Text(trip == nil ? "Start a trip" : "Trip").font(.title3.bold())
                    Spacer()
                    Button("Cancel") { dismiss() }
                        .frame(minHeight: 44)
                }

                fields

                Text(note)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityIdentifier("trip-note")

                buttons
            }
            .padding(20)
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollDismissesKeyboard(.interactively)
        .tint(Theme.accent)
        .presentationDetents([.height(trip == nil ? 440 : 540)])
        .presentationDragIndicator(.visible)
        .presentationBackground(Theme.background)
        .alert("Couldn't save", isPresented: $saveFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Nothing was changed. Please try again.")
        }
    }

    private var fields: some View {
        VStack(spacing: 0) {
            TextField("Trip name", text: $name)
                .submitLabel(.done)
                .frame(minHeight: 52)
                .accessibilityIdentifier("trip-name")
            Divider()
            HStack {
                Text("Currency")
                Spacer()
                if isCurrencyLocked {
                    Text(currency?.name ?? "").foregroundStyle(.secondary)
                } else {
                    currencyMenu
                }
            }
            .frame(minHeight: 52)
            Divider()
            HStack(spacing: 2) {
                Text("S$1 = \(currency?.symbol ?? "")")
                TextField("Rate", text: $rateText)
                    .keyboardType(.decimalPad)
                    .monospacedDigit()
                    .frame(minHeight: 44)
                    .disabled(currency == nil)
                    .accessibilityLabel("Exchange rate for S$1")
                    .accessibilityIdentifier("trip-rate")
                    // Typing replaces the old rate. Otherwise a tap can put the
                    // cursor before it, turning 100 into 125100.
                    .onReceive(
                        NotificationCenter.default.publisher(for: UITextField.textDidBeginEditingNotification)
                    ) { notification in
                        guard let field = notification.object as? UITextField,
                              field.keyboardType == .decimalPad else { return }
                        DispatchQueue.main.async { field.selectAll(nil) }
                    }
            }
            .frame(minHeight: 52)
        }
        .padding(.horizontal, 16)
        .background(Theme.surface, in: .rect(cornerRadius: Theme.cornerRadius))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.cornerRadius)
                .strokeBorder(Theme.border)
        }
    }

    private var currencyMenu: some View {
        Menu {
            Picker("Currency", selection: $currency) {
                ForEach(Currency.common) { option($0) }
                Divider()
                ForEach(Currency.others) { option($0) }
            }
        } label: {
            HStack(spacing: 8) {
                Text(currency?.name ?? "Choose")
                Image(systemName: "chevron.up.chevron.down").font(.footnote.bold())
            }
            .frame(minHeight: 44)
        }
        // A rate typed for one currency would be wrong for another.
        .onChange(of: currency) { rateText = "" }
        .accessibilityLabel("Currency, \(currency?.name ?? "not chosen")")
        .accessibilityIdentifier("trip-currency")
    }

    private func option(_ currency: Currency) -> some View {
        Text("\(currency.code) \u{00B7} \(currency.name)").tag(Currency?.some(currency))
    }

    private var buttons: some View {
        VStack(spacing: 8) {
            Button(action: save) {
                Text(trip == nil ? "Start trip" : "Save changes")
                    // White is unreadable on the pale dark-mode accent.
                    .foregroundStyle(canSave ? Theme.background : Color.secondary)
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 36)
            }
            .buttonStyle(.borderedProminent)
            .disabled(!canSave || isFinished)

            if let trip, let record {
                if record.endDay == nil {
                    Button("End trip") { setEndDay(LocalDay(), for: trip) }
                        .frame(minHeight: 44)
                        .disabled(isFinished)
                } else if trips.active == nil {
                    Button("Resume trip") { setEndDay(nil, for: trip) }
                        .frame(minHeight: 44)
                        .disabled(isFinished)
                }
                if expenses.on(tripID: record.id).isEmpty {
                    Button("Delete trip", role: .destructive) { finish { try $0.delete(trip) } }
                        .frame(minHeight: 44)
                        .disabled(isFinished)
                }
            }
        }
    }

    /// Amounts already recorded are in this currency.
    private var isCurrencyLocked: Bool {
        guard let record else { return false }
        return expenses.on(tripID: record.id).contains { $0.local != nil }
    }

    private var rate: ExchangeRate? { ExchangeRate(rateText) }
    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var canSave: Bool { !trimmedName.isEmpty && currency != nil && rate != nil }

    /// The example shows at once if a rate was typed the wrong way round.
    private var note: String {
        var parts: [String] = []
        if let currency, let rate {
            let amount = 1_000 * currency.unit
            parts.append("\(currency.format(amount)) is \(Money.format(cents: rate.cents(for: amount, in: currency))).")
        }
        parts.append(
            trip == nil
                ? "Trip spending stays out of your weekly budget. You can change the rate at any time."
                : "A new rate applies from now on. Expenses already recorded keep theirs."
        )
        return parts.joined(separator: " ")
    }

    private func save() {
        guard let currency, let rate else { return }
        finish { store in
            if let trip {
                try store.update(
                    trip, name: trimmedName, currency: currency, rate: rate,
                    endDay: record?.endDay.map(LocalDay.init(key:))
                )
            } else {
                try store.startTrip(name: trimmedName, currency: currency, rate: rate)
            }
        }
    }

    private func setEndDay(_ day: LocalDay?, for trip: Trip) {
        finish { try $0.update(trip, name: trip.name, currency: trip.currency, rate: trip.rate, endDay: day) }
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
