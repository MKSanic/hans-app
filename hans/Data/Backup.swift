import Foundation

/// The contents of a backup file: every expense, the budget and the trips, as
/// JSON. Version 1 files have no details, incomes or plans. Version 2 files have
/// no trips. Version 3 files have no trip budgets, and every plan has its own
/// projection.
struct Backup: Codable {
    struct Record: Codable, Equatable {
        let id: UUID
        let cents: Int
        let category: ExpenseCategory
        let details: String?
        let day: Int
        let createdAt: Date
        let timeZoneID: String
        let tripID: UUID?
        let localAmount: Int?
        let localRate: Int?
    }

    struct TripRecord: Codable, Equatable {
        let id: UUID
        let name: String
        let currency: String
        let rate: Int
        let startedAt: Date
        let startDay: Int
        let endDay: Int?
        let budgetCents: Int?
        let plannedEndDay: Int?
    }

    /// Read first, so a file from a newer version gets a clear message.
    private struct Header: Decodable {
        let format: String
        let version: Int
    }

    private static let formatName = "hans-backup"
    private static let currentVersion = 4

    private let format: String
    private let version: Int
    let expenses: [Record]
    let incomes: [Budget.Income]?
    let plans: [Budget.Plan]?
    let trips: [TripRecord]?

    var hasBudget: Bool { incomes?.isEmpty == false || plans?.isEmpty == false }
    var isEmpty: Bool { expenses.isEmpty && !hasBudget && trips?.isEmpty != false }

    init(expenses: [Record], incomes: [Budget.Income], plans: [Budget.Plan], trips: [TripRecord]) {
        format = Self.formatName
        version = Self.currentVersion
        self.expenses = expenses
        self.incomes = incomes
        self.plans = plans
        self.trips = trips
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
              backup.hasValidBudget,
              backup.hasValidTrips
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

    /// Every trip expense must also have its trip in the file.
    var hasValidTrips: Bool {
        let trips = trips ?? []
        let ids = Set(trips.map(\.id))
        return ids.count == trips.count
            && trips.allSatisfy(\.isValid)
            && trips.filter { $0.endDay == nil }.count <= 1
            && expenses.allSatisfy { $0.tripID.map(ids.contains) ?? true }
    }
}

private extension Backup.Record {
    var isValid: Bool {
        (1...AmountEntry.maximumCents).contains(cents) && LocalDay.isValid(key: day) && hasValidLocalPrice
    }

    private var hasValidLocalPrice: Bool {
        switch (localAmount, localRate) {
        case (nil, nil): true
        case (let amount?, let rate?):
            tripID != nil
                && (1...Currency.maximumLocalAmount).contains(amount)
                && ExchangeRate.validValues.contains(rate)
        default: false
        }
    }
}

private extension Backup.TripRecord {
    var isValid: Bool {
        !name.isEmpty
            && Currency.isValid(code: currency)
            && ExchangeRate.validValues.contains(rate)
            && LocalDay.isValid(key: startDay)
            && (endDay.map(LocalDay.isValid) ?? true)
            && (budgetCents.map((1...AmountEntry.maximumCents).contains) ?? true)
            && (plannedEndDay.map { LocalDay.isValid(key: $0) && $0 >= startDay } ?? true)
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
