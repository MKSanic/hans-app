import SwiftData
import SwiftUI

/// What each trip has cost, newest first. Hidden until there is a trip.
struct TripSection: View {
    let today: LocalDay

    @Query private var expenses: [Expense]
    @Query(sort: \Trip.startedAt, order: .reverse) private var trips: [Trip]
    @State private var sheet: TripSheet.Target?

    var body: some View {
        if !trips.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text("Trips")
                    .font(.title3.bold())
                    .accessibilityAddTraits(.isHeader)

                VStack(spacing: 0) {
                    ForEach(trips) { trip in
                        if trip.id != trips.first?.id { Divider() }
                        row(trip)
                    }
                }
                .padding(.horizontal, 16)
                .background(Theme.surface, in: .rect(cornerRadius: Theme.cornerRadius))
                .overlay {
                    RoundedRectangle(cornerRadius: Theme.cornerRadius)
                        .strokeBorder(Theme.border)
                }
            }
            .sheet(item: $sheet) { TripSheet(target: $0) }
        }
    }

    private func row(_ trip: Trip) -> some View {
        let spent = expenses.on(tripID: trip.id)
        return Button {
            sheet = .init(trip)
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline) {
                    Text(trip.name)
                        .fontWeight(.medium)
                        .multilineTextAlignment(.leading)
                    Spacer()
                    Text(Money.format(cents: spent.totalCents))
                        .font(.title3.bold())
                        .monospacedDigit()
                }
                .foregroundStyle(Color.primary)
                HStack(alignment: .firstTextBaseline) {
                    Text(dates(trip))
                    Spacer()
                    Text(paid(spent, in: trip.currency))
                        .monospacedDigit()
                        .multilineTextAlignment(.trailing)
                }
                .font(.footnote)
                .foregroundStyle(Color.secondary)
            }
            .padding(.vertical, 12)
            .frame(minHeight: 60)
            .contentShape(.rect)
        }
        .buttonStyle(PressableStyle())
        .accessibilityHint("Opens this trip")
        .accessibilityIdentifier("trip-row")
    }

    /// "¥12,000 + $50.00 in SGD", so the two parts are never mistaken for one.
    private func paid(_ expenses: [Expense], in currency: Currency) -> String {
        let local = expenses.compactMap(\.local?.amount)
        let sgd = expenses.filter { $0.local == nil }
        var parts: [String] = []
        if !local.isEmpty { parts.append(currency.format(local.reduce(0, +))) }
        if !sgd.isEmpty { parts.append("\(Money.format(cents: sgd.totalCents)) in SGD") }
        return parts.isEmpty ? "Nothing recorded yet" : parts.joined(separator: " + ")
    }

    private func dates(_ trip: Trip) -> String {
        let start = LocalDay(key: trip.startDay)
        guard let endDay = trip.endDay else { return "Since \(start.shortTitle)" }
        let year = endDay / 10_000 == today.key / 10_000 ? "" : " \(endDay / 10_000)"
        let end = LocalDay(key: endDay).shortTitle + year
        return start.key == endDay ? end : "\(start.shortTitle) \u{2013} \(end)"
    }
}
