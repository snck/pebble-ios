import XCTest
@testable import Pebble

final class DayStateTests: XCTestCase {
    private let today = "2026-10-31"

    func testPastDays() {
        XCTAssertEqual(DayState.compute(date: "2026-10-28", today: today, hasExpenses: true, isNoSpend: false), .logged)
        XCTAssertEqual(DayState.compute(date: "2026-10-28", today: today, hasExpenses: false, isNoSpend: true), .noSpend)
        XCTAssertEqual(DayState.compute(date: "2026-10-28", today: today, hasExpenses: false, isNoSpend: false), .unlogged)
    }

    func testTodayStates() {
        XCTAssertEqual(DayState.compute(date: today, today: today, hasExpenses: true, isNoSpend: false), .logged)
        XCTAssertEqual(DayState.compute(date: today, today: today, hasExpenses: false, isNoSpend: true), .noSpend)
        XCTAssertEqual(DayState.compute(date: today, today: today, hasExpenses: false, isNoSpend: false), .unlogged)
    }

    func testFutureAlwaysWins() {
        XCTAssertEqual(DayState.compute(date: "2026-11-01", today: today, hasExpenses: false, isNoSpend: false), .future)
        XCTAssertEqual(DayState.compute(date: "2026-11-01", today: today, hasExpenses: true, isNoSpend: true), .future)
    }

    func testExpensesWinOverNoSpend() {
        XCTAssertEqual(DayState.compute(date: "2026-10-28", today: today, hasExpenses: true, isNoSpend: true), .logged)
    }
}
