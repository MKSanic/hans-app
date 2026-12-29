/// Money is always whole SGD cents, never a floating-point value.
enum Money {
    static func format(cents: Int) -> String {
        let remainder = cents % 100
        return "$\(cents / 100).\(remainder < 10 ? "0" : "")\(remainder)"
    }
}
