/// Provisional icons (SF Symbols).
extension ExpenseCategory {
    var symbolName: String {
        switch self {
        case .food: "fork.knife"
        case .snack: "cup.and.saucer"
        case .transport: "tram"
        case .groceries: "cart"
        case .fun: "gamecontroller"
        case .gift: "gift"
        case .oneOff: "tag"
        }
    }
}
