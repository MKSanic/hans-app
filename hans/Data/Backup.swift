import Foundation

/// The contents of a backup file: every expense and the budget, as JSON.
/// Version 1 files have no details, incomes or plans.
struct Backup: Codable {
    struct Record: Codable, Equatable {
        let id: UUID
        let cents: Int
        let category: ExpenseCategory
        let details: String?
        let day: Int
        let createdAt: Date
        let timeZoneID: String
    }

    /// Read first, so a file from a newer version gets a clear message.
    private struct Header: Decodable {
        let format: String
        let version: Int
    }

    private static let formatName = "hans-backup"
    private static let currentVersion = 2

    private let format: String
    private let version: Int
    let expenses: [Record]
    let incomes: [Budget.Income]?
    let plans: [Budget.Plan]?

    var hasBudget: Bool { incomes?.isEmpty == false || plans?.isEmpty == false }
    var isEmpty: Bool { expenses.isEmpty && !hasBudget }

    init(expenses: [Record], incomes: [Budget.Income], plans: [Budget.Plan]) {
        format = Self.formatName
        version = Self.currentVersion
        self.expenses = expenses
        self.incomes = incomes
        self.plans = plans
    }

    /// Rejects the whole file if any part of it is wrong.
    init(data: Data) throws {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        guard let header = try? decoder.decode(Header.self, from: data),
              header.format == Self.formatName
        else { throw BackupError.notABackup }
        guard header.version <= Self.currentVersion else { throw BackupError.newerVersion }
        guard let backup = try? decoder.decode(Backup.self, from: data),
              backup.expenses.allSatisfy(\.isValid),
              Set(backup.expenses.map(\.id)).count == backup.expenses.count,
              backup.hasValidBudget
        else { throw BackupError.damaged }
        self = backup
    }

    func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(self)
    }
}

private extension Backup {
    var hasValidBudget: Bool {
        let incomes = incomes ?? []
        let plans = plans ?? []
        return Set(incomes.map(\.month)).count == incomes.count
            && Set(plans.map(\.month)).count == plans.count
            && incomes.allSatisfy { Month.isValid(key: $0.month) && (0...AmountEntry.maximumCents).contains($0.cents) }
            && plans.allSatisfy {
                Month.isValid(key: $0.month)
                    && (1...AmountEntry.maximumCents).contains($0.projectedIncomeCents)
                    && (1...100).contains($0.spendingPercent)
            }
    }
}

private extension Backup.Record {
    var isValid: Bool {
        (1...AmountEntry.maximumCents).contains(cents) && LocalDay.isValid(key: day)
    }
}

enum BackupError: LocalizedError {
    case notABackup, newerVersion, damaged

    var errorDescription: String? {
        switch self {
        case .notABackup: "This file isn't a hans backup."
        case .newerVersion: "This backup was made by a newer version of hans. Update the app first."
        case .damaged: "This backup file is damaged."
        }
    }
}
