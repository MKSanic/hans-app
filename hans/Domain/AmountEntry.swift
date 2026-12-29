/// An SGD amount typed on the keypad, held as whole cents.
/// Digits fill in from the right: 1, 2, 5, 0 becomes $12.50.
struct AmountEntry {
    static let maximumCents = 9_999_999 // $99,999.99

    private(set) var cents = 0

    init(cents: Int = 0) {
        self.cents = cents
    }

    var formatted: String { Money.format(cents: cents) }

    mutating func append(_ digit: Int) {
        let next = cents * 10 + digit
        guard (0...9).contains(digit), next <= Self.maximumCents else { return }
        cents = next
    }

    mutating func deleteLast() {
        cents /= 10
    }
}
