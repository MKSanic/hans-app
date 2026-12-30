import SwiftData
import XCTest
@testable import hans

final class CurrencyTests: XCTestCase {
    private let yen = Currency(code: "JPY")
    private let euro = Currency(code: "EUR")

    func testFormats() {
        XCTAssertEqual(yen.format(0), "¥0")
        XCTAssertEqual(yen.format(1_200), "¥1,200")
        XCTAssertEqual(Currency(code: "VND").format(1_500_000), "₫1,500,000")
        XCTAssertEqual(euro.format(5), "€0.05")
        XCTAssertEqual(euro.format(123_456), "€1,234.56")
        XCTAssertEqual(Currency.sgd.format(123_456), "$1234.56")
    }

    func testRatesAreReadExactly() {
        XCTAssertEqual(ExchangeRate("115", decimalSeparator: ".")?.tenThousandths, 1_150_000)
        XCTAssertEqual(ExchangeRate("0.6725", decimalSeparator: ".")?.tenThousandths, 6_725)
        XCTAssertEqual(ExchangeRate(".5", decimalSeparator: ".")?.tenThousandths, 5_000)
        XCTAssertEqual(ExchangeRate("0,67", decimalSeparator: ",")?.tenThousandths, 6_700)
        for text in ["", ".", "0", "0.00001", "-1", "1.2.3", "20,000", "abc", "10000000"] {
            XCTAssertNil(ExchangeRate(text, decimalSeparator: "."), text)
        }
        for text in ["115", "0.6725", "3.4", "100"] {
            XCTAssertEqual(ExchangeRate(text, decimalSeparator: ".")?.text, text)
        }
    }

    func testValuesInSGD() {
        let rate = ExchangeRate(tenThousandths: 1_150_000)
        XCTAssertEqual(rate.cents(for: 1_200, in: yen), 1_043)
        XCTAssertEqual(rate.cents(for: 0, in: yen), 0)
        XCTAssertEqual(rate.cents(for: 1, in: yen), 1)
        XCTAssertEqual(ExchangeRate(tenThousandths: 1_000_000_000).cents(for: 1, in: yen), 1, "Never nothing")
        XCTAssertEqual(ExchangeRate(tenThousandths: 5_000).cents(for: 1_250, in: euro), 2_500)
        // The largest amount at the smallest rate must not overflow.
        XCTAssertGreaterThan(
            ExchangeRate(tenThousandths: 1).cents(for: Currency.maximumLocalAmount, in: yen),
            AmountEntry.maximumCents
        )
    }
}

/// The saved data as it was in 0.5.1.
private enum Version051 {
    @Model
    final class Expense {
        @Attribute(.unique) var id: UUID
        var cents: Int
        var details: String = ""
        var categoryID: String
        var day: Int
        var createdAt: Date
        var timeZoneID: String

        init(cents: Int, details: String, categoryID: String, day: Int) {
            id = UUID()
            self.cents = cents
            self.details = details
            self.categoryID = categoryID
            self.day = day
            createdAt = Date(timeIntervalSince1970: 1_798_500_000)
            timeZoneID = "Asia/Singapore"
        }
    }
}

@MainActor
final class TripStoreTests: XCTestCase {
    private var containers: [ModelContainer] = []
    private let yen = Currency(code: "JPY")
    private let rate = ExchangeRate(tenThousandths: 1_000_000)

    private func makeStore(at url: URL? = nil) throws -> ExpenseStore {
        let url = url ?? .temporaryDirectory.appending(path: "\(UUID().uuidString).store")
        let container = try ExpenseStore.makeContainer(at: url)
        containers.append(container)
        return ExpenseStore(context: container.mainContext)
    }

    private func trips(_ store: ExpenseStore) throws -> [Trip] {
        try store.context.fetch(FetchDescriptor<Trip>(sortBy: [SortDescriptor(\.startedAt)]))
    }

    private func startTrip(_ store: ExpenseStore) throws -> Trip {
        try store.startTrip(name: "Japan", currency: yen, rate: rate)
        return try XCTUnwrap(trips(store).active)
    }

    func testDataSavedBy051StillOpens() throws {
        let url = URL.temporaryDirectory.appending(path: "\(UUID().uuidString).store")
        try autoreleasepool {
            let old = try ModelContainer(
                for: Version051.Expense.self, MonthlyIncome.self, BudgetPlan.self,
                configurations: ModelConfiguration(url: url)
            )
            old.mainContext.insert(
                Version051.Expense(cents: 1250, details: "Lunch", categoryID: "food", day: 20261229)
            )
            old.mainContext.insert(MonthlyIncome(.init(month: 202612, cents: 310_000)))
            old.mainContext.insert(
                BudgetPlan(.init(month: 202612, projectedIncomeCents: 300_000, spendingPercent: 50))
            )
            try old.mainContext.save()
        }

        let store = try makeStore(at: url)
        let backup = try store.makeBackup()
        XCTAssertEqual(backup.expenses.map(\.cents), [1250])
        XCTAssertEqual(backup.expenses.map(\.details), ["Lunch"])
        XCTAssertEqual(backup.incomes?.map(\.cents), [310_000])
        XCTAssertEqual(backup.plans?.count, 1)
        XCTAssertEqual(backup.trips, [])
        XCTAssertEqual(try store.context.fetch(FetchDescriptor<Expense>()).usual.count, 1)

        let trip = try startTrip(store)
        try store.add(cents: 1_000, category: .food, tripID: trip.id, local: .init(amount: 1_000, rate: rate))
        let saved = try makeStore(at: url).makeBackup()
        XCTAssertEqual(saved.expenses.count, 2)
        XCTAssertEqual(saved.trips?.map(\.name), ["Japan"])
    }

    func testVersion2BackupsStillRestore() throws {
        let json = """
        {"format":"hans-backup","version":2,"expenses":[{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF",\
        "cents":100,"category":"food","details":"Lunch","day":20261229,"createdAt":1798500000,\
        "timeZoneID":"Asia/Singapore"}],"incomes":[{"month":202612,"cents":5}],\
        "plans":[{"month":202612,"projectedIncomeCents":1,"spendingPercent":50}]}
        """
        let store = try makeStore()
        try store.restore(Backup(data: Data(json.utf8)))
        let expense = try XCTUnwrap(store.context.fetch(FetchDescriptor<Expense>()).first)
        XCTAssertEqual(expense.details, "Lunch")
        XCTAssertNil(expense.tripID)
        XCTAssertNil(expense.local)
        XCTAssertEqual(try store.makeBackup().plans?.count, 1)
    }

    func testANewRateOnlyAppliesFromNowOn() throws {
        let store = try makeStore()
        let trip = try startTrip(store)
        try store.add(cents: 1_000, category: .food, tripID: trip.id, local: .init(amount: 1_000, rate: rate))
        try store.update(trip, name: "Japan", currency: yen, rate: .init(tenThousandths: 1_250_000), endDay: nil)

        let expense = try XCTUnwrap(store.context.fetch(FetchDescriptor<Expense>()).first)
        XCTAssertEqual(expense.cents, 1_000)
        XCTAssertEqual(expense.local, .init(amount: 1_000, rate: rate))
        XCTAssertEqual(trip.rate.text, "125")
    }

    func testUsualSpendingHasNoTripOrLocalAmount() throws {
        let store = try makeStore()
        let trip = try startTrip(store)
        let local = LocalPrice(amount: 1_000, rate: rate)
        try store.add(cents: 1_000, category: .food, tripID: trip.id, local: local)
        try store.add(cents: 500, category: .gift)
        var all = try store.context.fetch(FetchDescriptor<Expense>())
        XCTAssertEqual(all.usual.totalCents, 500)
        XCTAssertEqual(all.on(tripID: trip.id).totalCents, 1_000)

        let expense = try XCTUnwrap(all.on(tripID: trip.id).first)
        try store.update(expense, cents: 1_000, category: .food, details: "", tripID: nil, local: local)
        XCTAssertNil(expense.local)
        all = try store.context.fetch(FetchDescriptor<Expense>())
        XCTAssertEqual(all.usual.totalCents, 1_500)
    }

    func testTripRules() throws {
        let store = try makeStore()
        let trip = try startTrip(store)
        XCTAssertThrowsError(try store.startTrip(name: "Two", currency: yen, rate: rate), "One at a time")
        try store.add(cents: 1_000, category: .food, tripID: trip.id, local: .init(amount: 1_000, rate: rate))
        XCTAssertThrowsError(try store.delete(trip), "Its expense would lose its trip")
        XCTAssertThrowsError(
            try store.update(trip, name: "Japan", currency: Currency(code: "KRW"), rate: rate, endDay: nil)
        )
        XCTAssertEqual(trip.currency, yen)

        try store.update(trip, name: "Japan", currency: yen, rate: rate, endDay: LocalDay())
        XCTAssertNil(try trips(store).active)
        try store.startTrip(name: "Two", currency: yen, rate: rate)
        XCTAssertThrowsError(try store.update(trip, name: "Japan", currency: yen, rate: rate, endDay: nil))
        XCTAssertFalse(trip.isActive)
        try store.delete(XCTUnwrap(trips(store).active))
        XCTAssertEqual(try trips(store).map(\.name), ["Japan"])
    }

    func testBackupHoldsTripsAndNeverOverwrites() throws {
        let store = try makeStore()
        let trip = try startTrip(store)
        try store.add(cents: 1_000, category: .food, tripID: trip.id, local: .init(amount: 1_000, rate: rate))
        try store.add(cents: 5_000, category: .fun, tripID: trip.id)
        let backup = try Backup(data: store.makeBackup().encoded())

        let fresh = try makeStore()
        try fresh.restore(backup)
        let restored = try fresh.makeBackup()
        XCTAssertEqual(restored.expenses, backup.expenses)
        XCTAssertEqual(restored.trips, backup.trips)

        try store.update(trip, name: "Tokyo", currency: yen, rate: rate, endDay: nil)
        XCTAssertTrue(try store.restore(backup).isEmpty)
        XCTAssertEqual(try trips(store).map(\.name), ["Tokyo"])
    }

    func testRestoringDuringATripLeavesOnlyThatOneOn() throws {
        let store = try makeStore()
        let trip = try startTrip(store)
        try store.add(cents: 1_000, category: .food, tripID: trip.id)
        let backup = try Backup(data: store.makeBackup().encoded())

        let other = try makeStore()
        try other.startTrip(name: "Korea", currency: Currency(code: "KRW"), rate: rate)
        try other.restore(backup)
        XCTAssertEqual(try trips(other).count, 2)
        XCTAssertEqual(try trips(other).filter(\.isActive).map(\.name), ["Korea"])
        XCTAssertNoThrow(try Backup(data: other.makeBackup().encoded()))
    }

    func testDamagedTripsAreRejected() throws {
        func file(trip: String, extra: String = "") -> Data {
            Data("""
            {"format":"hans-backup","version":3,"trips":[\(trip)],"expenses":[{\
            "id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","cents":100,"category":"food","day":20261229,\
            "createdAt":1798500000,"timeZoneID":"Asia/Singapore"\(extra)}]}
            """.utf8)
        }
        func trip(currency: String = "JPY", rate: Int = 1_150_000, startDay: Int = 20261228) -> String {
            """
            {"id":"7F9619FF-8B86-D011-B42D-00C04FC964FF","name":"Japan","currency":"\(currency)",\
            "rate":\(rate),"startedAt":1798400000,"startDay":\(startDay)}
            """
        }
        func check(_ data: Data, line: UInt = #line) {
            XCTAssertThrowsError(try Backup(data: data), line: line) {
                XCTAssertEqual($0 as? BackupError, .damaged, line: line)
            }
        }
        let onTrip = #","tripID":"7F9619FF-8B86-D011-B42D-00C04FC964FF""#
        XCTAssertNoThrow(try Backup(data: file(trip: trip(), extra: onTrip + #","localAmount":1,"localRate":1"#)))
        check(file(trip: "", extra: onTrip))
        check(file(trip: trip(), extra: onTrip + #","localAmount":1"#))
        check(file(trip: trip(), extra: onTrip + #","localAmount":0,"localRate":1"#))
        check(file(trip: trip(), extra: #","localAmount":1,"localRate":1"#))
        check(file(trip: trip(currency: "SGD")))
        check(file(trip: trip(rate: 0)))
        check(file(trip: trip(startDay: 20260230)))
        check(file(trip: trip() + "," + trip()))
    }
}
