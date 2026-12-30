import SwiftData
import XCTest
@testable import hans

final class DomainTests: XCTestCase {
    func testMoneyFormat() {
        XCTAssertEqual(Money.format(cents: 0), "$0.00")
        XCTAssertEqual(Money.format(cents: 5), "$0.05")
        XCTAssertEqual(Money.format(cents: 1250), "$12.50")
    }

    func testAmountEntryStopsAtTheMaximum() {
        var entry = AmountEntry(cents: AmountEntry.maximumCents)
        entry.append(1)
        XCTAssertEqual(entry.cents, AmountEntry.maximumCents)
        entry.deleteLast()
        XCTAssertEqual(entry.cents, 999_999)
    }

    func testDayFollowsTheLocalTimeZone() throws {
        let singapore = try XCTUnwrap(TimeZone(identifier: "Asia/Singapore"))
        let midnight = try Date("2026-12-31T16:00:00Z", strategy: .iso8601)
        XCTAssertEqual(LocalDay(midnight.addingTimeInterval(-1), timeZone: singapore).key, 20261231)
        XCTAssertEqual(LocalDay(midnight, timeZone: singapore).key, 20270101)
        XCTAssertEqual(LocalDay(midnight, timeZone: .gmt).key, 20261231)
    }

    func testDayTitles() {
        let today = LocalDay(key: 20270101)
        XCTAssertEqual(LocalDay(key: 20261231).title(today: today), "Yesterday")
        XCTAssertTrue(LocalDay(key: 20261230).title(today: today).contains("2026"))
        XCTAssertFalse(LocalDay(key: 20261230).title(today: LocalDay(key: 20261225)).contains("2026"))
    }
}

@MainActor
final class ExpenseStoreTests: XCTestCase {
    func testChangesAreOnDisk() throws {
        let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appending(path: "test.store")
        let singapore = try XCTUnwrap(TimeZone(identifier: "Asia/Singapore"))
        let date = try Date("2026-12-31T16:00:00Z", strategy: .iso8601)

        let container = try ExpenseStore.makeContainer(at: url)
        let store = ExpenseStore(context: container.mainContext)
        try store.add(cents: 1250, category: .food, date: date, timeZone: singapore)
        try store.add(cents: 300, category: .snack, date: date, timeZone: singapore)

        // A second container reads what is really in the file.
        func saved() throws -> [Expense] {
            let reader = try ExpenseStore.makeContainer(at: url)
            containers.append(reader)
            return try reader.mainContext.fetch(FetchDescriptor<Expense>(sortBy: [SortDescriptor(\.cents)]))
        }

        var expenses = try saved()
        XCTAssertEqual(expenses.map(\.cents), [300, 1250])
        XCTAssertEqual(expenses.map(\.category), [.snack, .food])
        XCTAssertEqual(expenses.map(\.day), [20270101, 20270101])
        XCTAssertEqual(expenses.map(\.createdAt), [date, date])
        XCTAssertEqual(expenses.map(\.timeZoneID), ["Asia/Singapore", "Asia/Singapore"])
        XCTAssertEqual(expenses.totalCents, 1550)

        let all = try container.mainContext.fetch(FetchDescriptor<Expense>(sortBy: [SortDescriptor(\.cents)]))
        try store.update(all[1], cents: 990, category: .gift, details: "", tripID: nil, local: nil)
        try store.delete(all[0])
        expenses = try saved()
        XCTAssertEqual(expenses.map(\.cents), [990])
        XCTAssertEqual(expenses.map(\.category), [.gift])
    }

    func testRestoreAddsOnlyWhatIsMissing() throws {
        let store = try makeStore()
        try store.add(cents: 1250, category: .food)
        try store.add(cents: 300, category: .snack)
        let backup = try Backup(data: store.makeBackup().encoded())
        XCTAssertEqual(backup.expenses.count, 2)

        // Edited after the backup: restoring must not undo the edit.
        let all = try store.context.fetch(FetchDescriptor<Expense>(sortBy: [SortDescriptor(\.cents)]))
        try store.update(all[1], cents: 990, category: .gift, details: "", tripID: nil, local: nil)
        try store.delete(all[0])
        XCTAssertEqual(try store.restore(backup).expenses.count, 1)
        XCTAssertEqual(try store.restore(backup).expenses.count, 0)
        XCTAssertEqual(try store.makeBackup().expenses.map(\.cents).sorted(), [300, 990])
    }

    func testBackupRestoresEveryDetailIntoAnEmptyApp() throws {
        let store = try makeStore()
        let singapore = try XCTUnwrap(TimeZone(identifier: "Asia/Singapore"))
        let date = try Date("2026-12-31T16:00:00Z", strategy: .iso8601)
        for (index, category) in ExpenseCategory.allCases.enumerated() {
            try store.add(cents: index + 1, category: category, date: date + Double(index), timeZone: singapore)
        }
        let original = try store.makeBackup()
        let fresh = try makeStore()
        XCTAssertEqual(try fresh.restore(Backup(data: original.encoded())).expenses.count, 7)
        XCTAssertEqual(try fresh.makeBackup().expenses, original.expenses)
    }

    func testBadBackupFilesAreRejected() throws {
        func check(_ json: String, _ expected: BackupError, line: UInt = #line) {
            XCTAssertThrowsError(try Backup(data: Data(json.utf8)), line: line) {
                XCTAssertEqual($0 as? BackupError, expected, line: line)
            }
        }
        func file(cents: Int = 100, category: String = "food", day: Int = 20261229, copies: Int = 1) -> String {
            let record = """
            {"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","cents":\(cents),"category":"\(category)",\
            "day":\(day),"createdAt":1798500000,"timeZoneID":"Asia/Singapore"}
            """
            let records = Array(repeating: record, count: copies).joined(separator: ",")
            return "{\"format\":\"hans-backup\",\"version\":1,\"expenses\":[\(records)]}"
        }
        XCTAssertEqual(try Backup(data: Data(file().utf8)).expenses.count, 1)
        check("hello", .notABackup)
        check("{\"format\":\"other\",\"version\":1}", .notABackup)
        check("{\"format\":\"hans-backup\",\"version\":5}", .newerVersion)
        check(String(file().dropLast(2)), .notABackup) // cut short
        check(file(cents: 0), .damaged)
        check(file(category: "rent"), .damaged)
        check(file(day: 20260230), .damaged)
        check(file(copies: 2), .damaged)
    }

    func testDailyBackupRunsOncePerDay() async throws {
        let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        func files() throws -> [URL] {
            try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
                .sorted { $0.lastPathComponent < $1.lastPathComponent }
        }
        let suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let daily = DailyBackup(defaults: defaults)
        let store = try makeStore()
        let calendar = Calendar.current
        let morning = calendar.startOfDay(for: .now).addingTimeInterval(9 * 3600)
        let tomorrow = try XCTUnwrap(calendar.date(byAdding: .day, value: 1, to: morning))

        try store.add(cents: 1250, category: .food)
        await daily.runIfDue(store, date: morning)
        XCTAssertEqual(try files().count, 0, "No folder chosen yet")

        try daily.setFolder(folder)
        await daily.runIfDue(store, date: morning)
        await daily.runIfDue(store, date: morning.addingTimeInterval(3600))
        XCTAssertEqual(try files().count, 1)

        try store.add(cents: 300, category: .snack)
        await daily.runIfDue(store, date: tomorrow)
        XCTAssertEqual(try files().map { try Backup(data: Data(contentsOf: $0)).expenses.count }, [1, 2])
        XCTAssertFalse(defaults.bool(forKey: DailyBackup.Key.failed))
    }

    func testFailedDailyBackupIsReportedAndRetried() async throws {
        let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let daily = DailyBackup(defaults: defaults)
        let store = try makeStore()
        try store.add(cents: 1250, category: .food)
        try daily.setFolder(folder)

        try FileManager.default.removeItem(at: folder)
        await daily.runIfDue(store)
        XCTAssertTrue(defaults.bool(forKey: DailyBackup.Key.failed))
        XCTAssertEqual(defaults.double(forKey: DailyBackup.Key.lastBackup), 0)

        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        await daily.runIfDue(store)
        XCTAssertFalse(defaults.bool(forKey: DailyBackup.Key.failed))
        XCTAssertGreaterThan(defaults.double(forKey: DailyBackup.Key.lastBackup), 0)
    }

    private func makeStore() throws -> ExpenseStore {
        let url = URL.temporaryDirectory.appending(path: "\(UUID().uuidString).store")
        let container = try ExpenseStore.makeContainer(at: url)
        containers.append(container)
        return ExpenseStore(context: container.mainContext)
    }

    /// Keeps reader containers alive while their expenses are in use.
    private var containers: [ModelContainer] = []
}
