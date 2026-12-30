import Foundation

/// A currency, with amounts held as whole numbers of its smallest unit.
struct Currency: Hashable, Identifiable {
    static let sgd = Currency(code: "SGD")
    /// Shown first when choosing one for a trip.
    static let common = [
        "JPY", "MYR", "KRW", "THB", "TWD", "IDR", "VND", "CNY", "HKD", "PHP", "INR", "EUR", "GBP", "USD", "AUD", "NZD",
    ].map(Currency.init)
    static let others = Locale.commonISOCurrencyCodes.map(Currency.init).filter { $0 != sgd && !common.contains($0) }

    /// Currencies used without decimals. Saved amounts depend on this, so
    /// moving a currency in or out would change what they mean.
    private static let withoutDecimals: Set = [
        "CLP", "COP", "HUF", "IDR", "IRR", "ISK", "JPY", "KHR", "KRW", "LAK", "LBP", "MMK", "MNT", "PYG", "TWD",
        "UGX", "UZS", "VND", "XAF", "XOF", "XPF",
    ]
    private static let symbols = [
        "SGD": "$", "JPY": "¥", "MYR": "RM", "KRW": "₩", "THB": "฿", "TWD": "NT$", "IDR": "Rp", "VND": "₫",
        "CNY": "CN¥", "HKD": "HK$", "PHP": "₱", "INR": "₹", "EUR": "€", "GBP": "£", "USD": "US$", "AUD": "A$",
        "NZD": "NZ$",
    ]

    static let maximumLocalAmount = 99_999_999_999

    let code: String

    var id: String { code }
    var name: String { Locale.current.localizedString(forCurrencyCode: code) ?? code }
    var symbol: String { Self.symbols[code] ?? "\(code)\u{A0}" }
    /// How many of the smallest unit make one, such as 100 cents.
    var unit: Int { Self.withoutDecimals.contains(code) ? 1 : 100 }
    var maximumAmount: Int { self == .sgd ? AmountEntry.maximumCents : Self.maximumLocalAmount }

    /// "¥1,200" or "€12.50". SGD keeps the app's usual form.
    func format(_ amount: Int) -> String {
        if self == .sgd { return Money.format(cents: amount) }
        var whole = String(amount / unit)
        var end = whole.count - 3
        while end > 0 {
            whole.insert(",", at: whole.index(whole.startIndex, offsetBy: end))
            end -= 3
        }
        let rest = amount % unit
        return symbol + whole + (unit == 1 ? "" : ".\(rest < 10 ? "0" : "")\(rest)")
    }

    static func isValid(code: String) -> Bool {
        code.count == 3 && code.allSatisfy { ("A"..."Z").contains($0) } && code != sgd.code
    }
}
