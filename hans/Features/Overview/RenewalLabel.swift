import SwiftUI

/// Counts down to when the app has to be installed again. Quiet until the last
/// day, then hard to miss.
struct RenewalLabel: View {
    var body: some View {
        if let expiry = AppExpiry.date {
            TimelineView(.periodic(from: .now, by: 60)) { _ in
                label(Renewal(expiry: expiry, now: .current))
            }
        }
    }

    @ViewBuilder
    private func label(_ renewal: Renewal) -> some View {
        if renewal.isUrgent {
            Text(renewal.text)
                .font(.headline)
                .monospacedDigit()
                // White is hard to read on the lighter dark-mode red.
                .foregroundStyle(Theme.background)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Theme.farOver, in: .capsule)
                .accessibilityIdentifier("renewal")
        } else {
            Text(renewal.text)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("renewal")
        }
    }
}
