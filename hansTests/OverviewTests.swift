import XCTest
@testable import hans

final class RenewalTests: XCTestCase {
    private func renewal(_ seconds: Double) -> Renewal {
        let now = Date(timeIntervalSince1970: 1_798_500_000)
        return Renewal(expiry: now + seconds, now: now)
    }

    func testCountdownText() {
        let hour = 3_600.0
        let expected: [(Double, String)] = [
            (7 * 24 * hour, "Renew in 7 days"),
            (48 * hour - 1, "Renew in 1 day"),
            (24 * hour, "Renew in 1 day"),
            (24 * hour - 1, "Renew in 23h"),
            (hour, "Renew in 1h"),
            (hour - 1, "Renew in 59m"),
            (60, "Renew in 1m"),
            (59, "Renew now"),
            (-hour, "Renew now"),
        ]
        for (seconds, text) in expected { XCTAssertEqual(renewal(seconds).text, text) }
    }

    func testItIsUrgentUnderADay() {
        XCTAssertFalse(renewal(86_400).isUrgent)
        XCTAssertTrue(renewal(86_399).isUrgent)
    }

    /// The property list sits between the bytes of a signature.
    func testTheExpiryIsReadFromAProfile() throws {
        let plist = """
        <?xml version="1.0" encoding="UTF-8"?><plist version="1.0"><dict>\
        <key>ExpirationDate</key><date>2027-01-06T04:00:00Z</date></dict></plist>
        """
        let profile = Data([0x30, 0x82, 0xFF, 0x00]) + Data(plist.utf8) + Data([0xA0, 0x00, 0xFE])
        XCTAssertEqual(
            AppExpiry.expiry(inProfile: profile), try Date("2027-01-06T04:00:00Z", strategy: .iso8601)
        )
        XCTAssertNil(AppExpiry.expiry(inProfile: Data("nothing".utf8)))
    }
}

final class RecordedDaysTests: XCTestCase {
    private let today = LocalDay(key: 20261230) // a Wednesday

    private func keys(_ days: RecordedDays) -> [Int] { days.shown.map(\.day.key) }

    func testTheSevenDaysBeforeTodayShowByDefault() {
        let days = RecordedDays(keys: [20261230, 20261229, 20261223, 20261222], today: today, extraDays: 0)
        XCTAssertEqual(keys(days), [20261229, 20261223])
        XCTAssertTrue(days.hasMore)
    }

    func testShowMoreReachesEveryDay() {
        let old = (1...20).map { 20260100 + $0 }
        var extra = 0
        var days = RecordedDays(keys: old, today: today, extraDays: extra)
        XCTAssertEqual(keys(days), [])
        while days.hasMore {
            extra += RecordedDays.step
            days = RecordedDays(keys: old, today: today, extraDays: extra)
        }
        XCTAssertEqual(extra, 21)
        XCTAssertEqual(keys(days), old.reversed())
    }

    func testALineStartsEachNewWeek() {
        // Monday the 28th starts today's week. The 27th is a Sunday.
        let days = RecordedDays(
            keys: [20261229, 20261228, 20261227, 20261224, 20261215], today: today, extraDays: 7
        )
        XCTAssertEqual(days.shown.filter(\.startsWeek).map(\.day.key), [20261227, 20261215])
    }

    func testADayAfterTodayIsNeverHidden() {
        XCTAssertEqual(keys(RecordedDays(keys: [20270301], today: today, extraDays: 0)), [20270301])
    }

    @MainActor func testABackupCountsOnlyOnItsOwnDay() throws {
        let noon = LocalDay(key: 20261230).noon
        XCTAssertTrue(DailyBackup.isBackedUp(on: today, lastBackup: noon.timeIntervalSince1970))
        XCTAssertFalse(DailyBackup.isBackedUp(on: today.adding(days: 1), lastBackup: noon.timeIntervalSince1970))
        XCTAssertFalse(DailyBackup.isBackedUp(on: today, lastBackup: 0))
    }
}
