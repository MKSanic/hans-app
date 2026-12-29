/// The seven confirmed categories, in the order they appear on Record.
/// Raw values are stable identifiers.
enum ExpenseCategory: String, CaseIterable, Codable, Identifiable {
    case snack
    case transport
    case groceries
    case fun
    case gift
    case oneOff
    case food

    var id: String { rawValue }

    var name: String {
        switch self {
        case .food: "Food"
        case .snack: "Snack"
        case .transport: "Transport"
        case .groceries: "Groceries"
        case .fun: "Fun"
        case .gift: "Gift"
        case .oneOff: "One-off"
        }
    }
}
