import XCTest

@MainActor
final class CategoryOverflowUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testOverflowCategoriesShowMoreAndSurfacePickedCategory() {
        let app = XCUIApplication()
        app.launchArguments = ["-pebble-in-memory"]
        app.launch()

        // 1. With the 8 starter categories, all fit within 3 rows — no "More categories" button.
        let addExpenseButton = app.buttons["Add expense"]
        XCTAssertTrue(addExpenseButton.waitForExistence(timeout: 5))
        addExpenseButton.tap()

        let foodChip = app.buttons["Food & drinks"]
        XCTAssertTrue(foodChip.waitForExistence(timeout: 3))
        XCTAssertFalse(app.buttons["More categories"].exists)

        app.buttons["Cancel"].tap()

        // 2. Add 5 extra categories in Settings so chips overflow 3 rows.
        app.tabBars.buttons["Settings"].tap()
        let extras = ["Subscriptions", "Groceries", "Coffee & tea", "Fitness", "Travel & flights"]
        for name in extras {
            let addCategory = app.buttons["+ Add category"]
            if !addCategory.isHittable {
                app.swipeUp()
            }
            XCTAssertTrue(addCategory.waitForExistence(timeout: 3))
            addCategory.tap()

            let nameField = app.textFields["Name"]
            XCTAssertTrue(nameField.waitForExistence(timeout: 3))
            nameField.typeText(name)
            app.buttons["Save"].tap()
        }

        // 3. Open New expense sheet: "More categories" appears, and "Travel & flights" is overflowed.
        app.tabBars.buttons["Week"].tap()
        XCTAssertTrue(addExpenseButton.waitForExistence(timeout: 3))
        addExpenseButton.tap()

        let moreButton = app.buttons["More categories"]
        XCTAssertTrue(moreButton.waitForExistence(timeout: 3))
        XCTAssertFalse(app.buttons["Travel & flights"].exists)

        // 4. Open Category Picker, filter via search, and select "Travel & flights".
        moreButton.tap()

        let searchField = app.textFields["Search categories"]
        XCTAssertTrue(searchField.waitForExistence(timeout: 3))
        searchField.tap()
        searchField.typeText("travel")

        let travelRow = app.buttons["Travel & flights"]
        XCTAssertTrue(travelRow.waitForExistence(timeout: 3))
        travelRow.tap()

        // 5. Back on ExpenseSheet: "Travel & flights" is surfaced inline and selected, with "More" still available.
        let surfacedTravel = app.buttons["Travel & flights"]
        XCTAssertTrue(surfacedTravel.waitForExistence(timeout: 3))
        XCTAssertTrue(surfacedTravel.isSelected)
        XCTAssertTrue(app.buttons["More categories"].exists)

        // 6. Tapping a naturally visible chip selects it and drops the overflow chip back into overflow.
        XCTAssertTrue(foodChip.waitForExistence(timeout: 3))
        foodChip.tap()
        XCTAssertTrue(foodChip.isSelected)
        XCTAssertFalse(app.buttons["Travel & flights"].exists)
    }
}
