import XCTest

@MainActor
final class WeekSwipeUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testSwipingWeekStripChangesWeekWithoutSelectingStartDay() {
        let app = XCUIApplication()
        app.launch()

        let periodLabel = app.otherElements["period-nav-label"].exists
            ? app.otherElements["period-nav-label"]
            : app.staticTexts["period-nav-label"]
        XCTAssertTrue(periodLabel.waitForExistence(timeout: 5))
        XCTAssertTrue(periodLabel.label.hasPrefix("This week"), "Expected 'This week', got '\(periodLabel.label)'")

        let strip = app.otherElements["week-strip"]
        XCTAssertTrue(strip.waitForExistence(timeout: 5))

        // Start a right swipe directly on the first (Monday) day button and drag across the strip.
        let start = strip.coordinate(withNormalizedOffset: CGVector(dx: 0.12, dy: 0.5))
        let end = strip.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.5))
        start.press(forDuration: 0.02, thenDragTo: end)

        let lastWeekPredicate = NSPredicate(format: "label BEGINSWITH 'Last week'")
        let expectLastWeek = expectation(for: lastWeekPredicate, evaluatedWith: periodLabel)
        wait(for: [expectLastWeek], timeout: 3)

        // Swipe left across the strip to return to "This week".
        end.press(forDuration: 0.02, thenDragTo: start)

        let thisWeekPredicate = NSPredicate(format: "label BEGINSWITH 'This week'")
        let expectThisWeek = expectation(for: thisWeekPredicate, evaluatedWith: periodLabel)
        wait(for: [expectThisWeek], timeout: 3)

        // Tapping a day button (< 10pt drag) still selects that day while staying on "This week".
        let firstButton = strip.buttons.element(boundBy: 0)
        XCTAssertTrue(firstButton.exists)
        firstButton.tap()
        XCTAssertTrue(periodLabel.label.hasPrefix("This week"))
        XCTAssertTrue(firstButton.isSelected)
    }
}
