import Foundation

/// Money is always whole SGD cents, never a floating-point value.
enum Money {
    static func format(cents: Int) -> String {
        let remainder = cents % 100
        return "$\(cents / 100).\(remainder < 10 ? "0" : "")\(remainder)"
    }

    /// Reads a typed amount above zero, such as "1500" or "1500.50". Nil if it is
    /// anything else, has part of a cent, or is too large.
    static func cents(from text: String, decimalSeparator: String? = Locale.current.decimalSeparator) -> Int? {
        // Rates are typed the same way and read exactly, to four decimal places.
        guard let value = ExchangeRate(text, decimalSeparator: decimalSeparator)?.tenThousandths,
              value % 100 == 0,
              value / 100 <= AmountEntry.maximumCents
        else { return nil }
        return value / 100
    }

    /// The text to start from when changing an amount: "1500" or "1500.50".
    static func text(cents: Int) -> String {
        cents % 100 == 0 ? String(cents / 100) : String(format(cents: cents).dropFirst())
    }
}
