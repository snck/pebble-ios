import XCTest
@testable import Pebble

final class SwipeRulesTests: XCTestCase {
    func testAxisLock() {
        XCTAssertNil(SwipeRules.axisLock(dx: 0, dy: 0))
        XCTAssertNil(SwipeRules.axisLock(dx: 6, dy: 6))
        XCTAssertEqual(SwipeRules.axisLock(dx: 15, dy: 4), .x)
        XCTAssertEqual(SwipeRules.axisLock(dx: -15, dy: 4), .x)
        XCTAssertEqual(SwipeRules.axisLock(dx: 4, dy: 15), .y)
        XCTAssertEqual(SwipeRules.axisLock(dx: 10, dy: 10), .y)
    }

    func testSwipeOutcome() {
        XCTAssertEqual(SwipeRules.swipeOutcome(dx: -80, durationMs: 400), .next)
        XCTAssertEqual(SwipeRules.swipeOutcome(dx: 80, durationMs: 400), .prev)
        XCTAssertNil(SwipeRules.swipeOutcome(dx: -59, durationMs: 1000))
        XCTAssertEqual(SwipeRules.swipeOutcome(dx: -60, durationMs: 1000), .next)
        XCTAssertEqual(SwipeRules.swipeOutcome(dx: -30, durationMs: 60), .next)
        XCTAssertEqual(SwipeRules.swipeOutcome(dx: 30, durationMs: 60), .prev)
        XCTAssertNil(SwipeRules.swipeOutcome(dx: -20, durationMs: 20))
        XCTAssertNil(SwipeRules.swipeOutcome(dx: -30, durationMs: 300))
        XCTAssertNil(SwipeRules.swipeOutcome(dx: -40, durationMs: 0))
    }

    func testDragOffset() {
        XCTAssertEqual(SwipeRules.dragOffset(dx: -100, allowed: true), -100)
        XCTAssertEqual(SwipeRules.dragOffset(dx: -100, allowed: false), -25)
    }
}
