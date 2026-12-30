import Foundation

/// How much of a currency one Singapore dollar buys, to four decimal places.
struct ExchangeRate: Equatable {
    /// Up to 1,000,000 for S$1.
    static let validValues = 1...10_000_000_000

    let tenThousandths: Int

    init(tenThousandths: Int) {
        self.tenThousandths = tenThousandths
    }

    /// Reads "115" or "0.6725". A comma only counts where the phone uses it for
    /// decimals, so "20,000" is never taken as 20.
    init?(_ text: String, decimalSeparator: String? = Locale.current.decimalSeparator) {
        let text = decimalSeparator == "," ? text.replacingOccurrences(of: ",", with: ".") : text
        let parts = text.trimmingCharacters(in: .whitespaces).split(separator: ".", omittingEmptySubsequences: false)
        guard (1...2).contains(parts.count),
              parts.joined().allSatisfy({ ("0"..."9").contains($0) }),
              parts[0].count <= 7
        else { return nil }
        let decimals = parts.count == 2 ? String(parts[1]) : ""
        guard decimals.count <= 4,
              let value = Int(String(parts[0]) + decimals.padding(toLength: 4, withPad: "0", startingAt: 0)),
              Self.validValues.contains(value)
        else { return nil }
        tenThousandths = value
    }

    /// "115" or "0.6725"
    var text: String {
        var decimals = String(String(10_000 + tenThousandths % 10_000).dropFirst())
        while decimals.last == "0" { decimals.removeLast() }
        let whole = String(tenThousandths / 10_000)
        return decimals.isEmpty ? whole : "\(whole).\(decimals)"
    }

    /// "S$1 = ¥115"
    func description(in currency: Currency) -> String { "S$1 = \(currency.symbol)\(text)" }

    /// The value in SGD cents, rounded to the nearest one. Something that cost
    /// money is never recorded as nothing.
    func cents(for amount: Int, in currency: Currency) -> Int {
        guard amount > 0 else { return 0 }
        let top = amount * 100 * 10_000
        let bottom = currency.unit * tenThousandths
        return max(1, (top * 2 + bottom) / (bottom * 2))
    }
}

/// What was paid in a trip's currency, and the rate it was recorded at.
struct LocalPrice: Equatable {
    let amount: Int
    let rate: ExchangeRate
}
