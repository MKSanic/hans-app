import UIKit
import XCTest

/// Records expenses the way a person would and keeps a screenshot of each one.
final class ScreensTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    /// Launches with an empty store of its own, separate from the normal data.
    private func launchApp(renewIn hours: Double = 122.5) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["HANS_TEST_RENEW_HOURS"] = String(hours)
        app.launchEnvironment["HANS_TEST_STORE"] = UUID().uuidString
        app.launch()
        return app
    }

    /// An amount is a button once it has a budget to explain.
    private func element(_ id: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    /// Taps a coloured amount, keeps its legend, and closes it again.
    private func checkLegend(_ id: String, title: String, _ screenshot: String, in app: XCUIApplication) {
        element(id, in: app).tap()
        // A trip's name is also on the page behind, so wait for the legend itself.
        let line = app.staticTexts["Over budget"]
        XCTAssertTrue(line.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts[title].exists)
        capture(screenshot)
        app.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.97)).tap()
        XCTAssertTrue(line.waitForNonExistence(timeout: 5))
    }

    private func enter(_ digits: [Int], in app: XCUIApplication) {
        for digit in digits { app.buttons["key-\(digit)"].tap() }
    }

    private func add(_ category: String, _ digits: [Int], in app: XCUIApplication) {
        app.buttons["category-\(category)"].tap()
        XCTAssertTrue(app.staticTexts["amount"].waitForExistence(timeout: 5))
        enter(digits, in: app)
        app.buttons["Add expense"].tap()
        XCTAssertTrue(app.staticTexts["amount"].waitForNonExistence(timeout: 5))
    }

    func testEveryCategoryOpensItsSheet() {
        let app = launchApp()
        let categories = [
            "food": "Food", "snack": "Snack", "transport": "Transport",
            "groceries": "Groceries", "fun": "Fun", "gift": "Gift", "oneOff": "One-off",
        ]
        for (id, name) in categories {
            let tile = app.buttons["category-\(id)"]
            XCTAssertTrue(tile.waitForExistence(timeout: 5), id)
            XCTAssertEqual(tile.label, name)
            tile.tap()
            XCTAssertTrue(app.staticTexts["amount"].waitForExistence(timeout: 5), id)
            XCTAssertEqual(app.staticTexts["amount"].label, "$0.00")
            app.buttons["Cancel"].tap()
            XCTAssertTrue(app.staticTexts["amount"].waitForNonExistence(timeout: 5), id)
        }
        XCTAssertEqual(app.staticTexts["today-total"].label, "$0.00", "Cancel records nothing")
    }

    func testCategoryOrder() {
        let app = launchApp()
        XCTAssertTrue(app.buttons["category-food"].waitForExistence(timeout: 10))
        let frame = { (id: String) in app.buttons["category-\(id)"].frame }
        let rows = [["snack", "transport"], ["groceries", "fun"], ["gift", "oneOff"]]
        for (index, row) in rows.enumerated() {
            XCTAssertEqual(frame(row[0]).minY, frame(row[1]).minY, accuracy: 1)
            XCTAssertLessThan(frame(row[0]).maxX, frame(row[1]).minX)
            let below = index + 1 < rows.count ? rows[index + 1][0] : "food"
            XCTAssertLessThan(frame(row[0]).maxY, frame(below).minY)
        }
        XCTAssertGreaterThan(frame("food").width, frame("snack").width * 1.9)
    }

    func testExpensesSurviveRestartAndCanBeEditedAndDeleted() {
        let app = launchApp()
        let total = app.staticTexts["today-total"]
        add("food", [1, 2, 5, 0], in: app)
        add("snack", [3, 0, 0], in: app)
        XCTAssertEqual(total.label, "$15.50")

        app.terminate()
        app.launch()
        XCTAssertTrue(total.waitForExistence(timeout: 10))
        XCTAssertEqual(total.label, "$15.50")

        app.swipeUp()
        app.buttons["expense-food"].tap()
        XCTAssertTrue(app.staticTexts["amount"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["amount"].label, "$12.50")
        app.buttons["key-delete"].tap()
        app.buttons["category-menu"].tap()
        app.buttons["Gift"].firstMatch.tap()
        let save = app.buttons["Save changes"]
        let menuClosed = expectation(for: NSPredicate(format: "isHittable == true"), evaluatedWith: save)
        wait(for: [menuClosed], timeout: 5)
        capture("edit")
        save.tap()
        XCTAssertTrue(app.buttons["expense-gift"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["expense-food"].exists)
        XCTAssertEqual(total.label, "$4.25")

        XCTAssertTrue(app.staticTexts["amount"].waitForNonExistence(timeout: 5))
        app.buttons["expense-snack"].tap()
        app.buttons["Delete expense"].tap()
        XCTAssertTrue(app.buttons["Delete"].waitForExistence(timeout: 5))
        capture("edit-delete")
        app.buttons["Delete"].firstMatch.tap()
        XCTAssertTrue(app.buttons["expense-snack"].waitForNonExistence(timeout: 5))
        XCTAssertEqual(total.label, "$1.25")
    }

    /// Uses the real system save and open screens.
    func testBackupBringsBackADeletedExpense() {
        let app = launchApp()
        let total = app.staticTexts["today-total"]
        add("food", [1, 2, 5, 0], in: app)

        app.tabBars.buttons["Overview"].tap()
        app.buttons["Back up now"].tap()
        // iOS labels this button "Move" or "Save", depending on its version.
        let save = app.buttons.matching(NSPredicate(format: "label IN {'Move', 'Save'}")).firstMatch
        XCTAssertTrue(save.waitForExistence(timeout: 20))
        capture("backup-1-save")
        save.tap()
        XCTAssertTrue(save.waitForNonExistence(timeout: 10))
        let backedUp = expectation(
            for: NSPredicate(format: "label BEGINSWITH 'Last backup'"),
            evaluatedWith: app.staticTexts["backup-status"]
        )
        wait(for: [backedUp], timeout: 10)

        app.tabBars.buttons["Record"].tap()
        app.swipeUp()
        app.buttons["expense-food"].tap()
        app.buttons["Delete expense"].tap()
        XCTAssertTrue(app.buttons["Delete"].waitForExistence(timeout: 5))
        app.buttons["Delete"].firstMatch.tap()
        XCTAssertTrue(app.buttons["expense-food"].waitForNonExistence(timeout: 5))

        app.tabBars.buttons["Overview"].tap()
        app.buttons["Restore from a file"].tap()
        let file = app.cells.containing(NSPredicate(format: "label CONTAINS 'hans backup'")).firstMatch
        // The screen can start on Recents, which doesn't always list the new file.
        if !file.waitForExistence(timeout: 10) {
            app.tabBars.buttons["Browse"].tap()
            let onMyIPhone = app.cells.containing(.staticText, identifier: "On My iPhone").firstMatch
            if !file.waitForExistence(timeout: 5), onMyIPhone.exists { onMyIPhone.tap() }
        }
        let found = file.waitForExistence(timeout: 20)
        capture("backup-2-open")
        XCTAssertTrue(found)
        let restore = app.alerts.buttons["Restore"]
        // iOS 26's file screen can ignore a tap and stay open, so tap the
        // file's picture, and again only while that screen is still there.
        for _ in 1...3 where !restore.exists && file.exists {
            file.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3)).tap()
            if restore.waitForExistence(timeout: 10) { break }
        }
        XCTAssertTrue(restore.exists)
        capture("backup-3-confirm")
        restore.tap()
        XCTAssertTrue(app.staticTexts["restore-result"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["restore-result"].label, "Restored 1 expense.")
        capture("backup-4-restored")
        app.tabBars.buttons["Record"].tap()
        XCTAssertEqual(total.label, "$12.50")
    }

    /// Opens hans the next day: yesterday's expense is still listed, and a new
    /// backup is made in the folder chosen the day before.
    func testNextDayKeepsExpensesAndBacksUp() {
        let app = launchApp()
        add("food", [1, 2, 5, 0], in: app)
        app.tabBars.buttons["Overview"].tap()
        app.buttons["Back up every day"].tap()
        let open = app.buttons["Open"]
        XCTAssertTrue(open.waitForExistence(timeout: 20))
        // The folder screen starts on Recents, which has nothing to choose.
        app.tabBars.buttons["Browse"].tap()
        let onMyIPhone = app.cells.containing(.staticText, identifier: "On My iPhone").firstMatch
        // The list of locations can have no Open button at all.
        if !(open.exists && open.isEnabled), onMyIPhone.waitForExistence(timeout: 5) { onMyIPhone.tap() }
        let canOpen = expectation(for: NSPredicate(format: "exists == true AND isEnabled == true"), evaluatedWith: open)
        let isReady = XCTWaiter.wait(for: [canOpen], timeout: 10) == .completed
        capture("daily-1-folder")
        XCTAssertTrue(isReady)
        open.tap()
        let status = app.staticTexts["backup-status"]
        let backedUp = expectation(for: NSPredicate(format: "label BEGINSWITH 'Last backup'"), evaluatedWith: status)
        wait(for: [backedUp], timeout: 10)
        XCTAssertTrue(app.buttons["Change daily backup folder"].exists)
        let firstBackup = status.label
        capture("daily-2-on")

        app.terminate()
        app.launchEnvironment["HANS_TEST_DAYS_LATER"] = "1"
        app.launch()
        XCTAssertTrue(app.staticTexts["today-total"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.staticTexts["today-total"].label, "$0.00")
        app.swipeUp()
        XCTAssertTrue(app.staticTexts["Yesterday"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["expense-food"].exists)
        capture("daily-3-yesterday")

        app.tabBars.buttons["Overview"].tap()
        let backedUpAgain = expectation(
            for: NSPredicate(format: "label BEGINSWITH 'Last backup' AND label != %@", firstBackup),
            evaluatedWith: status
        )
        wait(for: [backedUpAgain], timeout: 10)
        XCTAssertFalse(app.staticTexts["backup-failed"].exists)
        capture("daily-4-next-day")
    }

    func testRenewalStandsOutOnTheLastDay() {
        let app = launchApp(renewIn: 6.5)
        app.tabBars.buttons["Overview"].tap()
        let renewal = element("renewal", in: app)
        XCTAssertTrue(renewal.waitForExistence(timeout: 10))
        XCTAssertEqual(renewal.label, "Renew in 6h")
        capture("renew-urgent")
    }

    func testOlderDaysAreBehindShowMore() {
        let app = launchApp()
        add("food", [1, 2, 5, 0], in: app)
        for (days, category) in [("8", "snack"), ("9", "fun")] {
            app.terminate()
            app.launchEnvironment["HANS_TEST_DAYS_LATER"] = days
            app.launch()
            XCTAssertTrue(app.buttons["category-food"].waitForExistence(timeout: 10))
            add(category, [3, 0, 0], in: app)
        }
        app.swipeUp()
        XCTAssertTrue(app.buttons["expense-snack"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["expense-food"].exists, "Nine days ago")
        capture("older-1-hidden")
        app.buttons["Show more"].tap()
        XCTAssertTrue(app.buttons["expense-food"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Show more"].exists)
        app.swipeUp()
        XCTAssertTrue(
            app.descendants(matching: .any)
                .matching(NSPredicate(format: "identifier BEGINSWITH 'week-'")).firstMatch.exists
        )
        capture("older-2-shown")
    }

    /// The workflow sets the simulator's appearance and passes its name in.
    func testWalkThrough() throws {
        let name = ProcessInfo.processInfo.environment["APPEARANCE"] ?? "light"
        let app = launchApp()

        let food = app.buttons["category-food"]
        XCTAssertTrue(food.waitForExistence(timeout: 10))
        XCTAssertTrue(food.isHittable, "All categories fit without scrolling")
        capture("\(name)-1-record")
        XCTAssertEqual(try backgroundIsDark(), name == "dark", "Wrong appearance")

        food.tap()
        let amount = app.staticTexts["amount"]
        XCTAssertTrue(amount.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Add expense"].isEnabled, "$0.00 can't be added")
        enter([1, 2, 5, 0, 7], in: app)
        XCTAssertEqual(amount.label, "$125.07")
        app.buttons["key-delete"].tap()
        XCTAssertEqual(amount.label, "$12.50")
        capture("\(name)-2-amount")
        app.textFields["details"].tap()
        app.typeText("Lunch with Sam")
        XCTAssertTrue(app.buttons["Add expense"].isHittable)
        capture("\(name)-2-details")
        app.typeText("\n")
        XCTAssertTrue(app.buttons["key-1"].waitForExistence(timeout: 5))
        XCTAssertEqual(amount.label, "$12.50")

        app.buttons["Add expense"].tap()
        XCTAssertTrue(amount.waitForNonExistence(timeout: 5))
        add("transport", [1, 8, 0], in: app)
        XCTAssertEqual(app.staticTexts["today-total"].label, "$14.30")
        capture("\(name)-4-recorded")
        app.swipeUp()
        XCTAssertTrue(app.buttons["expense-food"].label.contains("Lunch with Sam"))
        capture("\(name)-5-list")
        app.tabBars.buttons["Overview"].tap()
        XCTAssertTrue(app.staticTexts["backup-status"].waitForExistence(timeout: 5))
        XCTAssertEqual(element("renewal", in: app).label, "Renew in 5 days")
        capture("\(name)-3-overview")
        checkBudget(name, in: app)
        checkTrip(name, in: app)
    }

    /// Records on a trip in yen, in SGD, and as usual spending.
    private func checkTrip(_ name: String, in app: XCUIApplication) {
        let amount = app.staticTexts["amount"]
        let note = app.staticTexts["amount-note"]
        let total = element("today-total", in: app)
        let spent = app.staticTexts["budget-spent"].label
        app.tabBars.buttons["Record"].tap()
        app.swipeDown()
        let usualTotal = total.label

        startTrip("115", in: app, capturing: "\(name)-t1-start")
        XCTAssertTrue(app.buttons["category-food"].isHittable, "All categories fit during a trip")
        capture("\(name)-t2-record")

        app.buttons["category-food"].tap()
        XCTAssertTrue(amount.waitForExistence(timeout: 5))
        XCTAssertEqual(amount.label, "¥0")
        enter([1, 2, 0, 0], in: app)
        XCTAssertEqual(amount.label, "¥1,200")
        XCTAssertEqual(note.label, "$10.43 at S$1 = ¥115")
        capture("\(name)-t3-yen")
        app.buttons["switch-trip"].tap()
        XCTAssertEqual(amount.label, "$10.43")
        XCTAssertEqual(note.label, "Counts towards your weekly budget")
        capture("\(name)-t4-usual")
        app.buttons["switch-trip"].tap()
        XCTAssertEqual(amount.label, "¥1,200")
        app.buttons["Add expense"].tap()
        XCTAssertTrue(amount.waitForNonExistence(timeout: 5))

        app.buttons["category-fun"].tap()
        XCTAssertTrue(amount.waitForExistence(timeout: 5))
        app.buttons["switch-currency"].tap()
        enter([5, 0, 0, 0], in: app)
        XCTAssertEqual(amount.label, "$50.00")
        capture("\(name)-t5-sgd")
        app.buttons["Add expense"].tap()
        XCTAssertTrue(amount.waitForNonExistence(timeout: 5))
        XCTAssertEqual(total.label, usualTotal, "Trips stay out of the day's total")
        app.swipeUp()
        capture("\(name)-t6-list")

        app.tabBars.buttons["Overview"].tap()
        XCTAssertEqual(app.staticTexts["budget-spent"].label, spent, "Trips stay out of the budget")
        let row = app.buttons["trip-row"]
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertTrue(row.label.contains("$60.43"), row.label)
        XCTAssertTrue(row.label.contains("¥1,200 + $50.00 in SGD"), row.label)
        app.swipeUp()
        capture("\(name)-t7-overview")
        row.tap()
        XCTAssertTrue(app.buttons["End trip"].waitForExistence(timeout: 5))
        capture("\(name)-t8-trip")

        let field = app.textFields["trip-budget"]
        field.tap()
        app.typeText("50")
        let addDay = app.buttons["Add planned last day"]
        XCTAssertTrue(addDay.waitForExistence(timeout: 5))
        addDay.tap()
        XCTAssertTrue(app.buttons["Remove planned last day"].waitForExistence(timeout: 5))
        capture("\(name)-t9-budget")
        app.buttons["Save changes"].tap()
        XCTAssertTrue(field.waitForNonExistence(timeout: 5))
        let tripTotal = element("trip-total", in: app)
        XCTAssertTrue(tripTotal.waitForExistence(timeout: 5))
        XCTAssertEqual(tripTotal.label, "$60.43")
        XCTAssertEqual(tripTotal.value as? String, "Over the trip's budget")
        capture("\(name)-t10-coloured")
        checkLegend("trip-total", title: "Japan", "\(name)-t11-legend", in: app)
    }

    private func startTrip(_ rate: String, in app: XCUIApplication, capturing screenshot: String? = nil) {
        app.buttons["trip-button"].tap()
        let start = app.buttons["Start trip"]
        XCTAssertTrue(start.waitForExistence(timeout: 5))
        XCTAssertFalse(start.isEnabled)
        app.textFields["trip-name"].tap()
        app.typeText("Japan\n")
        app.buttons["trip-currency"].tap()
        let yen = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'JPY'")).firstMatch
        XCTAssertTrue(yen.waitForExistence(timeout: 5))
        yen.tap()
        let field = app.textFields["trip-rate"]
        let canType = expectation(
            for: NSPredicate(format: "isEnabled == true AND isHittable == true"), evaluatedWith: field
        )
        wait(for: [canType], timeout: 5)
        field.tap()
        app.typeText(rate)
        if let screenshot { capture(screenshot) }
        XCTAssertTrue(start.isHittable, "The keyboard leaves the button in reach")
        start.tap()
        XCTAssertTrue(start.waitForNonExistence(timeout: 5))
        XCTAssertEqual(app.buttons["trip-button"].label, "Trip, Japan, Japanese Yen")
    }

    func testRateChangeKeepsEarlierExpensesAndTripEnds() {
        let app = launchApp()
        XCTAssertTrue(app.buttons["trip-button"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.buttons["trip-button"].label, "Start a trip")
        startTrip("100", in: app)
        add("food", [1, 0, 0, 0], in: app)

        app.buttons["trip-button"].tap()
        let field = app.textFields["trip-rate"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        app.typeText("125")
        XCTAssertEqual(field.value as? String, "125", "Typing replaces the old rate")
        capture("trip-rate")
        app.buttons["Save changes"].tap()
        XCTAssertTrue(field.waitForNonExistence(timeout: 5))
        add("snack", [1, 0, 0, 0], in: app)

        app.swipeUp()
        XCTAssertTrue(app.buttons["expense-snack"].label.contains("$8.00"))
        XCTAssertTrue(app.buttons["expense-food"].label.contains("$10.00"))
        app.buttons["expense-food"].tap()
        XCTAssertTrue(app.staticTexts["amount-note"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["amount-note"].label, "$10.00 at S$1 = ¥100")
        capture("trip-edit")
        app.buttons["Cancel"].tap()
        XCTAssertTrue(app.staticTexts["amount"].waitForNonExistence(timeout: 5))

        app.swipeDown()
        app.buttons["trip-button"].tap()
        XCTAssertTrue(app.buttons["End trip"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Delete trip"].exists, "A trip with expenses can't be deleted")
        app.buttons["End trip"].tap()
        XCTAssertTrue(app.buttons["End trip"].waitForNonExistence(timeout: 5))
        XCTAssertEqual(app.buttons["trip-button"].label, "Start a trip")
        add("gift", [5, 0, 0], in: app)
        XCTAssertEqual(app.staticTexts["today-total"].label, "$5.00")
        app.tabBars.buttons["Overview"].tap()
        XCTAssertTrue(app.buttons["trip-row"].label.contains("$18.00"))
        capture("trip-ended")
    }

    func testATripWithoutExpensesCanBeDeleted() {
        let app = launchApp()
        XCTAssertTrue(app.buttons["trip-button"].waitForExistence(timeout: 10))
        startTrip("115", in: app)
        app.buttons["trip-button"].tap()
        XCTAssertTrue(app.buttons["Delete trip"].waitForExistence(timeout: 5))
        app.buttons["Delete trip"].tap()
        XCTAssertTrue(app.buttons["Delete trip"].waitForNonExistence(timeout: 5))
        XCTAssertEqual(app.buttons["trip-button"].label, "Start a trip")
        app.tabBars.buttons["Overview"].tap()
        XCTAssertTrue(app.staticTexts["backup-status"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["trip-row"].exists)
    }

    /// Sets the budget up, enters real income, then spends past the budget.
    private func checkBudget(_ name: String, in app: XCUIApplication) {
        let amount = app.staticTexts["amount"]
        app.buttons["Set up budget"].tap()
        XCTAssertTrue(amount.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Save income"].isEnabled)
        enter([3, 0, 0, 0, 0, 0], in: app)
        capture("\(name)-6-projected")
        app.buttons["Save income"].tap()
        XCTAssertTrue(amount.waitForNonExistence(timeout: 5))
        let budget = app.staticTexts["budget-total"]
        XCTAssertTrue(budget.waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["budget-spent"].label, "$14.30 spent")
        XCTAssertEqual(app.staticTexts["budget-state"].label, "left")
        XCTAssertTrue(app.staticTexts["budget-projected"].exists)
        XCTAssertEqual(element("budget-left", in: app).value as? String, "On track this week")
        XCTAssertTrue(app.buttons["income-projected"].label.contains("Projected for the month"))
        capture("\(name)-7-budget")

        let projected = budget.label
        app.buttons["income-received"].tap()
        XCTAssertTrue(amount.waitForExistence(timeout: 5))
        enter([4, 0, 0, 0, 0, 0], in: app)
        app.buttons["Save income"].tap()
        XCTAssertTrue(amount.waitForNonExistence(timeout: 5))
        XCTAssertNotEqual(budget.label, projected)
        XCTAssertTrue(app.buttons["income-received"].label.contains("$4000.00"))

        app.buttons["Next month"].tap()
        let nextProjection = app.buttons["income-projected"].label
        XCTAssertTrue(nextProjection.contains("Average of"), nextProjection)
        XCTAssertTrue(nextProjection.contains("$4000.00"), nextProjection)
        app.swipeUp()
        capture("\(name)-7-average")
        app.buttons["Previous month"].tap()
        app.swipeDown()

        let budgetLabel = budget.label
        let total = element("today-total", in: app)
        app.tabBars.buttons["Record"].tap()
        app.swipeDown()
        XCTAssertEqual(total.value as? String, "On track this week")
        capture("\(name)-8a-green")
        // The budget depends on today's date, so spend up to a share of it.
        let weekly = (Double(budgetLabel.filter { $0.isNumber || $0 == "." }) ?? 0) * 100
        XCTAssertGreaterThan(weekly, 0)
        var steps = [
            ("8c-orange", 1.2, "Over the weekly budget"),
            ("8d-bright-red", 1.7, "Over 1.5 times the weekly budget"),
            ("8e-dark-red", 2.2, "Over twice the weekly budget"),
        ]
        // On Sunday the days so far are the whole week, so there is no yellow.
        if Calendar.current.component(.weekday, from: Date()) != 1 {
            steps.insert(("8b-yellow", 0.95, "Ahead of this week's budget"), at: 0)
        }
        var spent = 1_430
        for (step, share, value) in steps {
            let cents = Int(weekly * share) - spent
            spent += cents
            add("oneOff", String(cents).compactMap(\.wholeNumberValue), in: app)
            XCTAssertEqual(total.value as? String, value)
            capture("\(name)-\(step)")
        }
        app.tabBars.buttons["Overview"].tap()
        XCTAssertEqual(app.staticTexts["budget-state"].label, "over budget")
        capture("\(name)-9-over")
        checkLegend("budget-left", title: "This week so far", "\(name)-9-legend", in: app)
    }

    /// Samples one background pixel near the left edge, halfway down.
    private func backgroundIsDark() throws -> Bool {
        let image = try XCTUnwrap(XCUIScreen.main.screenshot().image.cgImage)
        let point = CGRect(x: 6, y: image.height / 2, width: 1, height: 1)
        let pixel = try XCTUnwrap(image.cropping(to: point))
        var gray: UInt8 = 0
        let context = try XCTUnwrap(CGContext(
            data: &gray, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 1,
            space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue
        ))
        context.draw(pixel, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        return gray < 128
    }

    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
