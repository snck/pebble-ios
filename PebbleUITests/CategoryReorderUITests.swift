import XCTest

@MainActor
final class CategoryReorderUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testDragAndDropCategoryReorderingInSettings() {
        let app = XCUIApplication()
        app.launchArguments = ["-pebble-in-memory"]
        app.launch()

        // 1. Navigate to Settings and verify initial starter order.
        app.tabBars.buttons["Settings"].tap()

        let reorderButton = app.buttons["Reorder"]
        XCTAssertTrue(reorderButton.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["+ Add category"].exists)

        let foodBefore = app.staticTexts["Food & drinks"]
        let shoppingBefore = app.staticTexts["Shopping"]
        XCTAssertTrue(foodBefore.waitForExistence(timeout: 3))
        XCTAssertTrue(shoppingBefore.waitForExistence(timeout: 3))
        XCTAssertLessThan(foodBefore.frame.midY, shoppingBefore.frame.midY)

        // 2. Enter Reorder mode: "Done" replaces "Reorder" and "+ Add category" hides.
        reorderButton.tap()

        let doneButton = app.buttons["Done"]
        XCTAssertTrue(doneButton.waitForExistence(timeout: 3))
        XCTAssertFalse(app.buttons["+ Add category"].exists)

        // 3. Drag "Food & drinks" below "Shopping" using its trailing reorder handle.
        let foodCell = app.cells.containing(.staticText, identifier: "Food & drinks").firstMatch
        let shoppingCell = app.cells.containing(.staticText, identifier: "Shopping").firstMatch
        XCTAssertTrue(foodCell.waitForExistence(timeout: 3))
        XCTAssertTrue(shoppingCell.waitForExistence(timeout: 3))

        let dragStart = foodCell.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5))
        let dragEnd = shoppingCell.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.85))
        dragStart.press(forDuration: 0.1, thenDragTo: dragEnd)

        // 4. Exit Reorder mode and verify the new order.
        doneButton.tap()
        XCTAssertTrue(reorderButton.waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["+ Add category"].waitForExistence(timeout: 3))

        let foodAfter = app.staticTexts["Food & drinks"]
        let shoppingAfter = app.staticTexts["Shopping"]
        XCTAssertTrue(foodAfter.waitForExistence(timeout: 3))
        XCTAssertTrue(shoppingAfter.waitForExistence(timeout: 3))
        XCTAssertGreaterThan(foodAfter.frame.midY, shoppingAfter.frame.midY)

        // 5. Enter Reorder mode, switch tabs, and verify returning to Settings auto-exits Reorder mode
        //    while keeping the reordered category order.
        reorderButton.tap()
        XCTAssertTrue(doneButton.waitForExistence(timeout: 3))

        app.tabBars.buttons["Week"].tap()
        app.tabBars.buttons["Settings"].tap()

        XCTAssertTrue(reorderButton.waitForExistence(timeout: 3))
        XCTAssertFalse(doneButton.exists)
        XCTAssertGreaterThan(
            app.staticTexts["Food & drinks"].frame.midY,
            app.staticTexts["Shopping"].frame.midY
        )
    }
}
