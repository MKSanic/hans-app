import Foundation

/// How long until the app stops opening and has to be installed again.
struct Renewal {
    let secondsLeft: Int

    init(expiry: Date, now: Date) {
        secondsLeft = max(0, Int(expiry.timeIntervalSince(now)))
    }

    var isUrgent: Bool { secondsLeft < 86_400 }

    /// "Renew in 5 days", then "Renew in 6h". Rounded down, so there is never
    /// less time than it says.
    var text: String {
        let hours = secondsLeft / 3_600
        switch secondsLeft {
        case ..<60: return "Renew now"
        case ..<3_600: return "Renew in \(secondsLeft / 60)m"
        case ..<86_400: return "Renew in \(hours)h"
        default: return hours / 24 == 1 ? "Renew in 1 day" : "Renew in \(hours / 24) days"
        }
    }
}
