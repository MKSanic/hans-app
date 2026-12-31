import SwiftData
import XCTest
@testable import hans

final class BudgetTests: XCTestCase {
    private func plan(_ month: Int, _ cents: Int, _ percent: Int = 50) -> Budget.Plan {
        .init(month: month, projectedIncomeCents: cents, spendingPercent: percent)
    }

    func testWeekRunsMondayToSundayAcrossMonths() {
        let expected = [20261228, 20261229, 20261230, 20261231, 20270101, 20270102, 20270103]
        for key in expected {
            XCTAssertEqual(LocalDay(key: key).week.map(\.key), expected)
        }
        XCTAssertEqual(LocalDay(key: 20270104).week.first?.key, 20270104)
    }

    func testMonths() {
        XCTAssertEqual(Month(key: 202612).next.key, 202701)
        XCTAssertEqual(Month(key: 202701).previous.key, 202612)
        XCTAssertEqual(Month(key: 202802).dayCount, 29)
        XCTAssertFalse(Month.isValid(key: 202613))
    }

    func testNoBudgetUntilItIsSetUp() {
        let budget = Budget(incomes: [.init(month: 202612, cents: 300_000)], plans: [])
        XCTAssertNil(budget.week(containing: LocalDay(key: 20261230)))
        XCTAssertNil(budget.spending(on: LocalDay(key: 20261230), totals: [20261230: 999_999])?.pace)
    }

    func testFourWeeksOfFebruaryAddUpToExactlyHalfTheIncome() {
        // February 2027 starts on a Monday and has 28 days.
        let budget = Budget(incomes: [], plans: [plan(202702, 300_001)])
        let weeks = [20270201, 20270208, 20270215, 20270222].compactMap {
            budget.week(containing: LocalDay(key: $0))?.budgetCents
        }
        XCTAssertEqual(weeks.count, 4)
        XCTAssertEqual(weeks.reduce(0, +), 150_000)
    }

    func testRealIncomeReplacesTheProjectionForItsMonthOnly() throws {
        let day = LocalDay(key: 20261230)
        // $31 a day from the projection, $62 a day from December's real income.
        let plans = [plan(202612, 192_200)]
        let projected = try XCTUnwrap(Budget(incomes: [], plans: plans).week(containing: day))
        XCTAssertEqual(projected.budgetCents, 7 * 3_100)
        XCTAssertEqual(projected.projectedMonths.map(\.key), [202612, 202701])

        let incomes = [Budget.Income(month: 202612, cents: 384_400)]
        let real = try XCTUnwrap(Budget(incomes: incomes, plans: plans).week(containing: day))
        // January has no projection of its own, so it uses the average received.
        XCTAssertEqual(real.budgetCents, 7 * 6_200)
        XCTAssertEqual(real.projectedMonths.map(\.key), [202701])
    }

    func testANewPlanLeavesEarlierMonthsAlone() throws {
        let before = Budget(incomes: [], plans: [plan(202612, 192_200)])
        let after = Budget(incomes: [], plans: [plan(202701, 384_400, 100), plan(202612, 192_200)])
        let december = LocalDay(key: 20261215)
        XCTAssertEqual(after.week(containing: december)?.budgetCents, before.week(containing: december)?.budgetCents)
        // Four December days at $31 and three January days at $124.
        XCTAssertEqual(after.week(containing: LocalDay(key: 20270101))?.budgetCents, 4 * 3_100 + 3 * 12_400)
    }

    func testPaceChangesExactlyPastEachLimit() {
        let budget = Budget(incomes: [], plans: [plan(202612, 192_200)]) // $31 a day, $217 a week
        let wednesday = LocalDay(key: 20261216)
        let limits: [(Int, Spending.Pace, Spending.Pace)] = [
            (3 * 3_100, .onTrack, .ahead),
            (21_700, .ahead, .over),
            (32_550, .over, .farOver),
            (43_400, .farOver, .doubleOver),
        ]
        for (cents, atLimit, pastLimit) in limits {
            XCTAssertEqual(budget.spending(on: wednesday, totals: [wednesday.key: cents])?.pace, atLimit)
            XCTAssertEqual(budget.spending(on: wednesday, totals: [wednesday.key: cents + 1])?.pace, pastLimit)
        }
    }

    func testPaceFollowsTheWeekSoFar() {
        let budget = Budget(incomes: [], plans: [plan(202612, 192_200)])
        let totals = [
            20261213: 99_999, // the Sunday before doesn't count
            20261214: 5_000, // $50 against $31
            20261216: 1_000, // $60 against $93
            20261220: 20_000, // $260 against $217
        ]
        func pace(_ key: Int) -> Spending.Pace? { budget.spending(on: LocalDay(key: key), totals: totals)?.pace }
        XCTAssertEqual(pace(20261214), .ahead)
        XCTAssertEqual(pace(20261215), .onTrack, "A day without spending catches up")
        XCTAssertEqual(pace(20261216), .onTrack, "Later spending doesn't change earlier days")
        XCTAssertEqual(pace(20261220), .over)
        XCTAssertEqual(pace(20261221), .onTrack, "A new week starts fresh")
    }

    func testPaceUsesEachDaysOwnMonth() {
        // $31 a day in December and $124 a day in January.
        let budget = Budget(incomes: [], plans: [plan(202612, 192_200), plan(202701, 768_800)])
        let totals = [20261231: 12_401]
        XCTAssertEqual(budget.spending(on: LocalDay(key: 20261231), totals: totals)?.pace, .ahead)
        XCTAssertEqual(budget.spending(on: LocalDay(key: 20270101), totals: totals)?.pace, .onTrack)
    }
}

extension ExpenseStore {
    /// Sets a month's projection and the share from that month on.
    func setPlan(projectedIncomeCents: Int, spendingPercent: Int, date: Date = .current) throws {
        try setProjection(projectedIncomeCents, for: LocalDay(date).month)
        try setSpendingPercent(spendingPercent, date: date)
    }
}

final class ProjectionTests: XCTestCase {
    private let january = Month(key: 202701)
    private let plans = [Budget.Plan(month: 202609, projectedIncomeCents: 111, spendingPercent: 50)]

    func testMonthsWithoutAProjectionUseTheMeanOfTheThreeBefore() {
        let budget = Budget(incomes: [
            .init(month: 202609, cents: 999_999), // four months before doesn't count
            .init(month: 202610, cents: 100_000),
            .init(month: 202611, cents: 200_000),
            .init(month: 202612, cents: 300_001),
        ], plans: plans)
        let months = [202610, 202611, 202612].map(Month.init(key:))
        XCTAssertEqual(budget.projection(for: january), .init(cents: 200_000, source: .average(of: months)))
    }

    func testMissingMonthsAreLeftOutOfTheMean() {
        let budget = Budget(incomes: [
            .init(month: 202610, cents: 100_000), .init(month: 202612, cents: 200_001),
        ], plans: plans)
        let months = [202610, 202612].map(Month.init(key:))
        XCTAssertEqual(budget.projection(for: january), .init(cents: 150_001, source: .average(of: months)))
    }

    func testTheLastProjectionCarriesOnWithNothingToAverage() {
        XCTAssertEqual(
            Budget(incomes: [], plans: plans).projection(for: january), .init(cents: 111, source: .carried)
        )
        XCTAssertNil(Budget(incomes: [Budget.Income](), plans: [Budget.Plan]()).projection(for: january))
    }

    func testAnEnteredProjectionWinsOverTheMeanInItsMonthOnly() {
        let budget = Budget(
            incomes: [.init(month: 202612, cents: 200_000)],
            plans: plans + [.init(month: 202701, projectedIncomeCents: 5, spendingPercent: 50)]
        )
        XCTAssertEqual(budget.projection(for: january), .init(cents: 5, source: .entered))
        XCTAssertEqual(budget.projection(for: january.next)?.cents, 200_000)
    }
}

final class SpendingTests: XCTestCase {
    func testTheBarShowsTheSpendingAndTheDaysSoFar() {
        let week = Spending(spentCents: 25, budgetSoFarCents: 50, budgetCents: 100)
        XCTAssertEqual(week.spentFraction, 0.25)
        XCTAssertEqual(week.daysFraction, 0.5)
        XCTAssertEqual(week.leftCents, 75)
        XCTAssertEqual(Spending(spentCents: 300, budgetSoFarCents: 50, budgetCents: 100).spentFraction, 1)
        XCTAssertEqual(Spending(spentCents: 0, budgetSoFarCents: 0, budgetCents: 0).spentFraction, 0)
    }

    private func trip(_ spent: Int, end: Int?, ended: Bool = false, today: Int = 20261230) -> Spending {
        Spending(
            spentCents: spent, tripBudgetCents: 10_000, startDay: LocalDay(key: 20261228),
            plannedEndDay: end.map(LocalDay.init(key:)), hasEnded: ended, today: LocalDay(key: today)
        )
    }

    func testATripsBudgetIsSpreadOverItsPlannedDays() {
        // The third of ten days, across the new year.
        XCTAssertEqual(trip(0, end: 20270106).budgetSoFarCents, 3_000)
        XCTAssertEqual(trip(3_000, end: 20270106).pace, .onTrack)
        XCTAssertEqual(trip(3_001, end: 20270106).pace, .ahead)
        XCTAssertEqual(trip(10_001, end: 20270106).pace, .over)
        XCTAssertEqual(trip(15_001, end: 20270106).pace, .farOver)
        XCTAssertEqual(trip(20_001, end: 20270106).pace, .doubleOver)
        XCTAssertEqual(trip(0, end: 20270106, today: 20270201).budgetSoFarCents, 10_000, "Past the last day")
    }

    func testATripWithoutAPlannedDayHasNoMarkerOrYellow() {
        XCTAssertNil(trip(0, end: nil).daysFraction)
        XCTAssertEqual(trip(10_000, end: nil).pace, .onTrack)
        XCTAssertEqual(trip(10_001, end: nil).pace, .over)
    }

    func testAnEndedTripIsMeasuredAgainstItsWholeBudget() {
        XCTAssertEqual(trip(9_000, end: 20270106, ended: true).pace, .onTrack)
        XCTAssertEqual(trip(9_000, end: nil, ended: true).daysFraction, 1)
    }

    func testTypedBudgetsAreReadExactly() {
        XCTAssertEqual(Money.cents(from: "1500", decimalSeparator: "."), 150_000)
        XCTAssertEqual(Money.cents(from: "1500.5", decimalSeparator: "."), 150_050)
        XCTAssertEqual(Money.cents(from: "0,05", decimalSeparator: ","), 5)
        for text in ["", "0", "1.005", "-1", "abc", "99999999999"] {
            XCTAssertNil(Money.cents(from: text, decimalSeparator: "."), text)
        }
        XCTAssertEqual(Money.text(cents: 150_000), "1500")
        XCTAssertEqual(Money.text(cents: 150_005), "1500.05")
    }
}

/// The saved expense as it was in 0.4.0.
private enum Version040 {
    @Model
    final class Expense {
        @Attribute(.unique) var id: UUID
        var cents: Int
        var categoryID: String
        var day: Int
        var createdAt: Date
        var timeZoneID: String

        init(cents: Int, categoryID: String, day: Int) {
            id = UUID()
            self.cents = cents
            self.categoryID = categoryID
            self.day = day
            createdAt = Date(timeIntervalSince1970: 1_798_500_000)
            timeZoneID = "Asia/Singapore"
        }
    }
}

@MainActor
final class BudgetStoreTests: XCTestCase {
    private var containers: [ModelContainer] = []

    private func makeStore(at url: URL? = nil) throws -> ExpenseStore {
        let url = url ?? .temporaryDirectory.appending(path: "\(UUID().uuidString).store")
        let container = try ExpenseStore.makeContainer(at: url)
        containers.append(container)
        return ExpenseStore(context: container.mainContext)
    }

    func testExpensesSavedBy040StillOpen() throws {
        let url = URL.temporaryDirectory.appending(path: "\(UUID().uuidString).store")
        var id: UUID?
        try autoreleasepool {
            let old = try ModelContainer(for: Version040.Expense.self, configurations: ModelConfiguration(url: url))
            let expense = Version040.Expense(cents: 1250, categoryID: "food", day: 20261229)
            id = expense.id
            old.mainContext.insert(expense)
            try old.mainContext.save()
        }

        let store = try makeStore(at: url)
        let expense = try XCTUnwrap(store.context.fetch(FetchDescriptor<Expense>()).first)
        XCTAssertEqual(expense.id, id)
        XCTAssertEqual(expense.cents, 1250)
        XCTAssertEqual(expense.category, .food)
        XCTAssertEqual(expense.day, 20261229)
        XCTAssertEqual(expense.details, "")

        try store.update(expense, cents: 1250, category: .food, details: "Lunch", tripID: nil, local: nil)
        try store.setPlan(projectedIncomeCents: 300_000, spendingPercent: 50)
        let saved = try makeStore(at: url).makeBackup()
        XCTAssertEqual(saved.expenses.map(\.details), ["Lunch"])
        XCTAssertEqual(saved.plans?.count, 1)
    }

    func testVersion1BackupsStillRestore() throws {
        let json = """
        {"format":"hans-backup","version":1,"expenses":[{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF",\
        "cents":100,"category":"food","day":20261229,"createdAt":1798500000,"timeZoneID":"Asia/Singapore"}]}
        """
        let store = try makeStore()
        try store.setPlan(projectedIncomeCents: 300_000, spendingPercent: 50)
        XCTAssertEqual(try store.restore(Backup(data: Data(json.utf8))).expenses.count, 1)
        let result = try store.makeBackup()
        XCTAssertEqual(result.expenses.map(\.cents), [100])
        XCTAssertEqual(result.plans?.count, 1)
    }

    func testBackupHoldsDetailsAndBudgetAndNeverOverwrites() throws {
        let store = try makeStore()
        let month = Month(key: 202612)
        let date = try Date("2026-12-15T04:00:00Z", strategy: .iso8601)
        try store.add(cents: 1250, category: .food, details: "Lunch with Sam")
        try store.setIncome(310_000, for: month)
        try store.setPlan(projectedIncomeCents: 300_000, spendingPercent: 50, date: date)
        let backup = try Backup(data: store.makeBackup().encoded())

        let fresh = try makeStore()
        try fresh.restore(backup)
        let restored = try fresh.makeBackup()
        XCTAssertEqual(restored.expenses, backup.expenses)
        XCTAssertEqual(restored.expenses.first?.details, "Lunch with Sam")
        XCTAssertEqual(restored.incomes, [.init(month: 202612, cents: 310_000)])
        XCTAssertEqual(restored.plans, backup.plans)

        try fresh.setIncome(1, for: month)
        try fresh.setPlan(projectedIncomeCents: 2, spendingPercent: 40, date: date)
        XCTAssertTrue(try fresh.restore(backup).isEmpty)
        XCTAssertEqual(try fresh.makeBackup().incomes, [.init(month: 202612, cents: 1)])
        XCTAssertEqual(try fresh.makeBackup().plans?.map(\.spendingPercent), [40])
    }

    func testIncomeCanBeRemovedAndPlansAreKeptPerMonth() throws {
        let store = try makeStore()
        let december = try Date("2026-12-15T04:00:00Z", strategy: .iso8601)
        let january = try Date("2027-01-15T04:00:00Z", strategy: .iso8601)
        try store.setIncome(0, for: Month(key: 202612))
        XCTAssertEqual(try store.makeBackup().incomes?.count, 1)
        try store.setIncome(nil, for: Month(key: 202612))
        XCTAssertEqual(try store.makeBackup().incomes?.count, 0)

        try store.setPlan(projectedIncomeCents: 100, spendingPercent: 50, date: december)
        try store.setPlan(projectedIncomeCents: 200, spendingPercent: 50, date: december)
        try store.setPlan(projectedIncomeCents: 300, spendingPercent: 60, date: january)
        XCTAssertEqual(try store.makeBackup().plans?.map(\.projectedIncomeCents), [200, 300])
    }

    func testTheShareAndTheProjectionChangeSeparately() throws {
        let store = try makeStore()
        let december = try Date("2026-12-15T04:00:00Z", strategy: .iso8601)
        let january = try Date("2027-01-15T04:00:00Z", strategy: .iso8601)
        func budget() throws -> Budget {
            let backup = try Backup(data: store.makeBackup().encoded())
            return Budget(incomes: backup.incomes ?? [], plans: backup.plans ?? [])
        }
        try store.setPlan(projectedIncomeCents: 100, spendingPercent: 50, date: december)
        try store.setIncome(300, for: Month(key: 202612))

        // A new share must not turn January's average into an entered projection.
        try store.setSpendingPercent(60, date: january)
        XCTAssertEqual(try budget().spendingPercent(for: Month(key: 202612)), 50)
        XCTAssertEqual(try budget().spendingPercent(for: Month(key: 202701)), 60)
        XCTAssertEqual(
            try budget().projection(for: Month(key: 202701)),
            .init(cents: 300, source: .average(of: [Month(key: 202612)]))
        )

        try store.setProjection(500, for: Month(key: 202701))
        XCTAssertEqual(try budget().projection(for: Month(key: 202701)), .init(cents: 500, source: .entered))
        XCTAssertEqual(try budget().spendingPercent(for: Month(key: 202701)), 60)

        try store.setProjection(nil, for: Month(key: 202701))
        XCTAssertEqual(try budget().projection(for: Month(key: 202701))?.cents, 300)
        XCTAssertEqual(try budget().spendingPercent(for: Month(key: 202701)), 60)
    }

    func testDamagedBudgetsAreRejected() {
        func check(_ budget: String, line: UInt = #line) {
            let json = "{\"format\":\"hans-backup\",\"version\":2,\"expenses\":[],\(budget)}"
            XCTAssertThrowsError(try Backup(data: Data(json.utf8)), line: line) {
                XCTAssertEqual($0 as? BackupError, .damaged, line: line)
            }
        }
        check(#""incomes":[{"month":202613,"cents":1}]"#)
        check(#""incomes":[{"month":202612,"cents":-1}]"#)
        check(#""incomes":[{"month":202612,"cents":1},{"month":202612,"cents":2}]"#)
        check(#""plans":[{"month":202612,"projectedIncomeCents":1,"spendingPercent":101}]"#)
    }
}
