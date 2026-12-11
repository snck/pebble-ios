import XCTest

@MainActor
final class ReportDisclosureUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testProgressiveAmountDisclosureAndFilterBehavior() {
        let app = XCUIApplication()
        app.launchArguments = ["-pebble-in-memory"]
        app.launch()

        // 1. Log two variable expenses (123 + 77 = 200) and one fixed expense (300; combined = 500).
        addExpense(app: app, amount: "123", category: "Food & drinks")
        addExpense(app: app, amount: "77", category: "Transport")
        addExpense(app: app, amount: "300", category: "Housing")

        // 2. Navigate to Report tab and check initial layout & default hidden state.
        app.tabBars.buttons["Report"].tap()

        XCTAssertTrue(app.staticTexts["Where is my money going?"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.switches["Show amounts"].exists)
        XCTAssertTrue(app.staticTexts["Tap any category to see its amount."].exists)

        let includeFixedSwitch = app.switches["Include fixed costs"]
        XCTAssertTrue(includeFixedSwitch.exists)
        XCTAssertEqual(includeFixedSwitch.value as? String, "0")

        let foodRow = app.buttons["report-category-row-Food & drinks"]
        let transportRow = app.buttons["report-category-row-Transport"]
        let housingRow = app.buttons["report-category-row-Housing"]
        let monthlyTotal = app.buttons["report-monthly-total"]

        XCTAssertTrue(foodRow.waitForExistence(timeout: 3))
        XCTAssertTrue(transportRow.exists)
        XCTAssertFalse(housingRow.exists)
        XCTAssertTrue(monthlyTotal.exists)

        // No monetary amounts revealed initially.
        XCTAssertTrue(foodRow.label.contains("62%"))
        XCTAssertFalse(foodRow.label.contains("123"))
        XCTAssertTrue(transportRow.label.contains("38%"))
        XCTAssertFalse(transportRow.label.contains("77"))
        XCTAssertTrue(monthlyTotal.label.contains("Excluding fixed costs"))
        XCTAssertFalse(monthlyTotal.label.contains("200"))
        XCTAssertEqual(monthlyTotal.value as? String, "Hidden")

        // 3. Tap Food & drinks to reveal only its amount while keeping its percentage visible.
        foodRow.tap()
        XCTAssertTrue(foodRow.label.contains("62%"))
        XCTAssertTrue(foodRow.label.contains("123"))
        XCTAssertFalse(transportRow.label.contains("77"))
        XCTAssertFalse(monthlyTotal.label.contains("200"))

        // Tap Transport to reveal both simultaneously.
        transportRow.tap()
        XCTAssertTrue(foodRow.label.contains("123"))
        XCTAssertTrue(transportRow.label.contains("77"))

        // Tap Food & drinks again to hide it while keeping Transport revealed.
        foodRow.tap()
        XCTAssertFalse(foodRow.label.contains("123"))
        XCTAssertTrue(transportRow.label.contains("77"))

        // 4. Reveal Monthly total independently.
        monthlyTotal.tap()
        XCTAssertTrue(monthlyTotal.label.contains("Excluding fixed costs"))
        XCTAssertTrue(monthlyTotal.label.contains("200"))

        // 5. Turn on Include fixed costs:
        //    - Housing appears alongside variable categories.
        //    - Transport remains revealed.
        //    - Monthly total stays revealed and updates its caption and calculated value.
        toggleSwitch(includeFixedSwitch)
        XCTAssertEqual(includeFixedSwitch.value as? String, "1")
        XCTAssertTrue(housingRow.waitForExistence(timeout: 3))
        XCTAssertTrue(transportRow.label.contains("77"))
        XCTAssertFalse(housingRow.label.contains("300"))
        XCTAssertTrue(monthlyTotal.label.contains("Including fixed costs"))
        XCTAssertTrue(monthlyTotal.label.contains("500"))

        // Reveal Housing, then turn Include fixed costs OFF and back ON:
        // Housing must have its revealed state discarded while Transport stays revealed;
        // Monthly total keeps its current visibility state across filter toggles.
        housingRow.tap()
        XCTAssertTrue(housingRow.label.contains("300"))

        toggleSwitch(includeFixedSwitch)
        XCTAssertFalse(housingRow.exists)
        XCTAssertTrue(transportRow.label.contains("77"))
        XCTAssertTrue(monthlyTotal.label.contains("Excluding fixed costs"))
        XCTAssertTrue(monthlyTotal.label.contains("200"))

        // Hide Monthly total, then turn Include fixed costs back ON: Monthly total remains hidden.
        monthlyTotal.tap()
        XCTAssertEqual(monthlyTotal.value as? String, "Hidden")

        toggleSwitch(includeFixedSwitch)
        XCTAssertTrue(housingRow.waitForExistence(timeout: 3))
        XCTAssertFalse(housingRow.label.contains("300"))
        XCTAssertTrue(transportRow.label.contains("77"))
        XCTAssertTrue(monthlyTotal.label.contains("Including fixed costs"))
        XCTAssertEqual(monthlyTotal.value as? String, "Hidden")

        // 6. Leave Report tab and return: all amounts reset to hidden, includeFixed stays ON.
        monthlyTotal.tap()
        XCTAssertTrue(monthlyTotal.label.contains("500"))

        app.tabBars.buttons["Week"].tap()
        app.tabBars.buttons["Report"].tap()

        XCTAssertTrue(includeFixedSwitch.waitForExistence(timeout: 3))
        XCTAssertEqual(includeFixedSwitch.value as? String, "1")
        XCTAssertFalse(transportRow.label.contains("77"))
        XCTAssertFalse(housingRow.label.contains("300"))
        XCTAssertEqual(monthlyTotal.value as? String, "Hidden")
    }

    private func addExpense(app: XCUIApplication, amount: String, category: String) {
        let addButton = app.buttons["Add expense"]
        XCTAssertTrue(addButton.waitForExistence(timeout: 5))
        addButton.tap()

        let amountField = app.textFields["Amount"]
        XCTAssertTrue(amountField.waitForExistence(timeout: 3))
        amountField.tap()
        amountField.typeText(amount)

        let directChip = app.buttons[category]
        if directChip.waitForExistence(timeout: 1) {
            directChip.tap()
        } else {
            let moreChip = app.buttons["More categories"]
            XCTAssertTrue(moreChip.waitForExistence(timeout: 2))
            moreChip.tap()
            let pickerButton = app.buttons[category]
            XCTAssertTrue(pickerButton.waitForExistence(timeout: 3))
            pickerButton.tap()
        }

        let saveButton = app.buttons["Save"]
        XCTAssertTrue(saveButton.waitForExistence(timeout: 2))
        saveButton.tap()
        XCTAssertTrue(addButton.waitForExistence(timeout: 3))
    }

    private func toggleSwitch(_ toggle: XCUIElement) {
        let knob = toggle.switches.firstMatch
        if knob.exists {
            knob.tap()
        } else {
            toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        }
    }
}
