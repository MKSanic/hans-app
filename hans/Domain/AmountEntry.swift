/// An amount typed on the keypad, held as whole cents, or as the smallest unit
/// of another currency. Digits fill in from the right: 1, 2, 5, 0 becomes $12.50.
struct AmountEntry {
    static let maximumCents = 9_999_999 // $99,999.99

    let currency: Currency
    private(set) var cents = 0

    init(cents: Int = 0, currency: Currency = .sgd) {
        self.cents = cents
        self.currency = currency
    }

    var formatted: String { currency.format(cents) }

    mutating func append(_ digit: Int) {
        let next = cents * 10 + digit
        guard (0...9).contains(digit), next <= currency.maximumAmount else { return }
        cents = next
    }

    mutating func deleteLast() {
        cents /= 10
    }
}
