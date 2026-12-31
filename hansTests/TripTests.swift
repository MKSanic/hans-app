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

    @Model
    final class BudgetPlan {
        @Attribute(.unique) var month: Int
        var projectedIncomeCents: Int
        var spendingPercent: Int

        init(month: Int, projectedIncomeCents: Int, spendingPercent: Int) {
            self.month = month
            self.projectedIncomeCents = projectedIncomeCents
            self.spendingPercent = spendingPercent
        }
    }
}

/// The saved trip as it was in 0.6.0. Its budget was the same as in 0.5.1, and
/// its expenses are the same as now.
private enum Version060 {
    @Model
    final class Trip {
        @Attribute(.unique) var id: UUID
        var name: String
        var currencyCode: String
        var rateValue: Int
        var startedAt: Date
        var startDay: Int
        var endDay: Int?

        init(name: String, currencyCode: String, rateValue: Int, startDay: Int) {
            id = UUID()
            self.name = name
            self.currencyCode = currencyCode
            self.rateValue = rateValue
            startedAt = Date(timeIntervalSince1970: 1_798_400_000)
            self.startDay = startDay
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
                for: Version051.Expense.self, MonthlyIncome.self, Version051.BudgetPlan.self,
                configurations: ModelConfiguration(url: url)
            )
            old.mainContext.insert(
                Version051.Expense(cents: 1250, details: "Lunch", categoryID: "food", day: 20261229)
            )
            old.mainContext.insert(MonthlyIncome(.init(month: 202612, cents: 310_000)))
            old.mainContext.insert(
                Version051.BudgetPlan(month: 202612, projectedIncomeCents: 300_000, spendingPercent: 50)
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

    func testDataSavedBy060StillOpens() throws {
        let url = URL.temporaryDirectory.appending(path: "\(UUID().uuidString).store")
        try autoreleasepool {
            let old = try ModelContainer(
                for: Expense.self, MonthlyIncome.self, Version051.BudgetPlan.self, Version060.Trip.self,
                configurations: ModelConfiguration(url: url)
            )
            let trip = Version060.Trip(name: "Japan", currencyCode: "JPY", rateValue: 1_000_000, startDay: 20261228)
            old.mainContext.insert(trip)
            let expense = Expense(cents: 1_000, category: .food, details: "Ramen", date: .now, timeZone: .current)
            expense.setTrip(trip.id, local: .init(amount: 1_000, rate: rate))
            old.mainContext.insert(expense)
            old.mainContext.insert(
                Version051.BudgetPlan(month: 202612, projectedIncomeCents: 300_000, spendingPercent: 40)
            )
            try old.mainContext.save()
        }

        let store = try makeStore(at: url)
        let trip = try XCTUnwrap(trips(store).active)
        XCTAssertEqual(trip.name, "Japan")
        XCTAssertEqual(trip.rate, rate)
        XCTAssertNil(trip.spending(1_000, today: LocalDay()), "No budget until one is set")
        let backup = try store.makeBackup()
        XCTAssertEqual(backup.expenses.map(\.tripID), [trip.id])
        XCTAssertEqual(backup.expenses.map(\.localAmount), [1_000])
        XCTAssertEqual(
            backup.plans, [.init(month: 202612, projectedIncomeCents: 300_000, spendingPercent: 40)],
            "The projection still counts as entered"
        )

        try store.update(
            trip, name: "Japan", currency: yen, rate: rate, budgetCents: 150_000, plannedEndDay: nil, endDay: nil
        )
        XCTAssertEqual(try makeStore(at: url).makeBackup().trips?.map(\.budgetCents), [150_000])
    }

    func testVersion3BackupsStillRestore() throws {
        let json = """
        {"format":"hans-backup","version":3,"expenses":[{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF",\
        "cents":100,"category":"food","details":"Lunch","day":20261229,"createdAt":1798500000,\
        "timeZoneID":"Asia/Singapore","tripID":"7F9619FF-8B86-D011-B42D-00C04FC964FF",\
        "localAmount":115,"localRate":1150000}],"incomes":[],\
        "plans":[{"month":202612,"projectedIncomeCents":7,"spendingPercent":50}],\
        "trips":[{"id":"7F9619FF-8B86-D011-B42D-00C04FC964FF","name":"Japan","currency":"JPY",\
        "rate":1150000,"startedAt":1798400000,"startDay":20261228}]}
        """
        let store = try makeStore()
        try store.restore(Backup(data: Data(json.utf8)))
        let trip = try XCTUnwrap(trips(store).active)
        XCTAssertNil(trip.budgetCents)
        XCTAssertEqual(try store.context.fetch(FetchDescriptor<Expense>()).on(tripID: trip.id).totalCents, 100)
        let plans = try XCTUnwrap(store.makeBackup().plans)
        XCTAssertEqual(
            Budget(incomes: [], plans: plans).projection(for: Month(key: 202612)), .init(cents: 7, source: .entered)
        )
    }

    func testATripsBudgetIsKeptAndBackedUp() throws {
        let store = try makeStore()
        try store.startTrip(
            name: "Japan", currency: yen, rate: rate, budgetCents: 150_000, plannedEndDay: LocalDay().adding(days: 9)
        )
        let trip = try XCTUnwrap(trips(store).active)
        XCTAssertEqual(trip.spending(15_000, today: LocalDay())?.pace, .onTrack)
        XCTAssertEqual(trip.spending(15_001, today: LocalDay())?.pace, .ahead)

        let backup = try Backup(data: store.makeBackup().encoded())
        let fresh = try makeStore()
        try fresh.restore(backup)
        XCTAssertEqual(try trips(fresh).map(\.record), backup.trips)
        XCTAssertEqual(try trips(fresh).map(\.budgetCents), [150_000])
        XCTAssertEqual(try trips(fresh).map(\.plannedEndDay), [LocalDay().adding(days: 9).key])

        try store.update(
            trip, name: "Japan", currency: yen, rate: rate, budgetCents: nil, plannedEndDay: nil, endDay: nil
        )
        XCTAssertNil(trip.spending(15_000, today: LocalDay()))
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
        try store.update(trip, name: "Japan", currency: yen, rate: .init(tenThousandths: 1_250_000), budgetCents: nil, plannedEndDay: nil, endDay: nil)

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
            try store.update(trip, name: "Japan", currency: Currency(code: "KRW"), rate: rate, budgetCents: nil, plannedEndDay: nil, endDay: nil)
        )
        XCTAssertEqual(trip.currency, yen)

        try store.update(trip, name: "Japan", currency: yen, rate: rate, budgetCents: nil, plannedEndDay: nil, endDay: LocalDay())
        XCTAssertNil(try trips(store).active)
        try store.startTrip(name: "Two", currency: yen, rate: rate)
        XCTAssertThrowsError(try store.update(trip, name: "Japan", currency: yen, rate: rate, budgetCents: nil, plannedEndDay: nil, endDay: nil))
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

        try store.update(trip, name: "Tokyo", currency: yen, rate: rate, budgetCents: nil, plannedEndDay: nil, endDay: nil)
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
        func trip(
            currency: String = "JPY", rate: Int = 1_150_000, startDay: Int = 20261228, extra: String = ""
        ) -> String {
            """
            {"id":"7F9619FF-8B86-D011-B42D-00C04FC964FF","name":"Japan","currency":"\(currency)",\
            "rate":\(rate),"startedAt":1798400000,"startDay":\(startDay)\(extra)}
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
        XCTAssertNoThrow(try Backup(data: file(trip: trip(extra: #","budgetCents":1,"plannedEndDay":20261228"#))))
        check(file(trip: trip(extra: #","budgetCents":0"#)))
        check(file(trip: trip(extra: #","plannedEndDay":20261227"#)))
        check(file(trip: trip(extra: #","plannedEndDay":20270230"#)))
    }
}
