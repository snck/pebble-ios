import XCTest
@testable import Pebble

final class PebbleDateTests: XCTestCase {
    private var londonCalendar: Calendar {
        PebbleDate.gregorianCalendar(timeZone: TimeZone(identifier: "Europe/London")!)
    }

    func testRunsInDSTObservingZone() {
        let cal = londonCalendar
        let jan = cal.date(from: DateComponents(year: 2026, month: 1, day: 1, hour: 12))!
        let jul = cal.date(from: DateComponents(year: 2026, month: 7, day: 1, hour: 12))!
        XCTAssertNotEqual(cal.timeZone.secondsFromGMT(for: jan), cal.timeZone.secondsFromGMT(for: jul))
    }

    func testToISOAndFromISORoundTrip() {
        let cal = londonCalendar
        let d = PebbleDate.fromISO("2026-03-29", calendar: cal)!
        XCTAssertEqual(PebbleDate.toISO(d, calendar: cal), "2026-03-29")

        let late = cal.date(from: DateComponents(year: 2026, month: 1, day: 5, hour: 23, minute: 59))!
        let early = cal.date(from: DateComponents(year: 2026, month: 1, day: 5, hour: 0, minute: 0))!
        XCTAssertEqual(PebbleDate.toISO(late, calendar: cal), "2026-01-05")
        XCTAssertEqual(PebbleDate.toISO(early, calendar: cal), "2026-01-05")

        XCTAssertNil(PebbleDate.fromISO("2026-3-1", calendar: cal))
        XCTAssertNil(PebbleDate.fromISO("", calendar: cal))
    }

    func testAddDaysCrossesMonthYearAndDST() {
        let cal = londonCalendar
        XCTAssertEqual(PebbleDate.addDays("2026-01-31", by: 1, calendar: cal), "2026-02-01")
        XCTAssertEqual(PebbleDate.addDays("2026-12-31", by: 1, calendar: cal), "2027-01-01")
        XCTAssertEqual(PebbleDate.addDays("2026-03-01", by: -1, calendar: cal), "2026-02-28")
        XCTAssertEqual(PebbleDate.addDays("2028-03-01", by: -1, calendar: cal), "2028-02-29")

        // Europe/London DST transitions: 2026-03-29 forward, 2026-10-25 back.
        XCTAssertEqual(PebbleDate.addDays("2026-03-28", by: 1, calendar: cal), "2026-03-29")
        XCTAssertEqual(PebbleDate.addDays("2026-03-29", by: 1, calendar: cal), "2026-03-30")
        XCTAssertEqual(PebbleDate.addDays("2026-10-24", by: 1, calendar: cal), "2026-10-25")
        XCTAssertEqual(PebbleDate.addDays("2026-10-25", by: 1, calendar: cal), "2026-10-26")
        XCTAssertEqual(PebbleDate.addDays("2026-10-26", by: -7, calendar: cal), "2026-10-19")
    }

    func testStartOfWeekMondayFirst() {
        let cal = londonCalendar
        for d in PebbleDate.weekDays(weekStart: "2026-10-26", calendar: cal) {
            XCTAssertEqual(PebbleDate.startOfWeek(d, calendar: cal), "2026-10-26")
        }
        // Sunday is last day of week, not first.
        XCTAssertEqual(PebbleDate.startOfWeek("2026-11-01", calendar: cal), "2026-10-26")
        XCTAssertEqual(PebbleDate.startOfWeek("2026-11-02", calendar: cal), "2026-11-02")
        // Year boundary.
        XCTAssertEqual(PebbleDate.startOfWeek("2027-01-01", calendar: cal), "2026-12-28")
    }

    func testWeekDaysAcrossDST() {
        let cal = londonCalendar
        XCTAssertEqual(
            PebbleDate.weekDays(weekStart: "2026-10-19", calendar: cal),
            ["2026-10-19", "2026-10-20", "2026-10-21", "2026-10-22", "2026-10-23", "2026-10-24", "2026-10-25"]
        )
    }

    func testWeekMembershipAndFuture() {
        let cal = londonCalendar
        XCTAssertTrue(PebbleDate.isInWeek("2026-10-26", weekStart: "2026-10-26", calendar: cal))
        XCTAssertTrue(PebbleDate.isInWeek("2026-11-01", weekStart: "2026-10-26", calendar: cal))
        XCTAssertFalse(PebbleDate.isInWeek("2026-11-02", weekStart: "2026-10-26", calendar: cal))
        XCTAssertFalse(PebbleDate.isInWeek("2026-10-25", weekStart: "2026-10-26", calendar: cal))

        XCTAssertTrue(PebbleDate.isCurrentWeek("2026-10-26", today: "2026-10-31", calendar: cal))
        XCTAssertFalse(PebbleDate.isCurrentWeek("2026-10-19", today: "2026-10-31", calendar: cal))

        XCTAssertTrue(PebbleDate.isFuture("2026-11-01", today: "2026-10-31"))
        XCTAssertFalse(PebbleDate.isFuture("2026-10-31", today: "2026-10-31"))
    }

    func testShiftWeeks() {
        let cal = londonCalendar
        XCTAssertEqual(PebbleDate.shiftWeeks("2026-10-29", weeks: -1, today: "2026-10-31", calendar: cal), "2026-10-22")
        XCTAssertEqual(PebbleDate.shiftWeeks("2026-10-22", weeks: 1, today: "2026-10-31", calendar: cal), "2026-10-29")
        XCTAssertEqual(PebbleDate.shiftWeeks("2026-10-29", weeks: -3, today: "2026-10-31", calendar: cal), "2026-10-08")
        // Clamps to today instead of landing in the future.
        XCTAssertEqual(PebbleDate.shiftWeeks("2026-10-25", weeks: 1, today: "2026-10-31", calendar: cal), "2026-10-31")
        XCTAssertEqual(PebbleDate.shiftWeeks("2026-10-31", weeks: 1, today: "2026-10-31", calendar: cal), "2026-10-31")
        // Crosses year boundary.
        XCTAssertEqual(PebbleDate.shiftWeeks("2027-01-01", weeks: -1, today: "2027-01-05", calendar: cal), "2026-12-25")
    }

    func testRelativeNames() {
        let cal = londonCalendar
        XCTAssertEqual(PebbleDate.relativeDayName("2026-10-31", today: "2026-10-31", calendar: cal), "Today")
        XCTAssertEqual(PebbleDate.relativeDayName("2026-10-30", today: "2026-10-31", calendar: cal), "Yesterday")
        XCTAssertNil(PebbleDate.relativeDayName("2026-10-29", today: "2026-10-31", calendar: cal))

        XCTAssertEqual(PebbleDate.relativeWeekName("2026-10-26", today: "2026-11-01", calendar: cal), "This week")
        XCTAssertEqual(PebbleDate.relativeWeekName("2026-10-19", today: "2026-11-01", calendar: cal), "Last week")
        XCTAssertNil(PebbleDate.relativeWeekName("2026-10-12", today: "2026-11-01", calendar: cal))
    }

    func testSecondsUntilNextDayHandles25HourDay() {
        let cal = londonCalendar
        let at23 = cal.date(from: DateComponents(year: 2026, month: 10, day: 31, hour: 23, minute: 0))!
        XCTAssertEqual(PebbleDate.secondsUntilNextDay(now: at23, calendar: cal), 3600, accuracy: 0.01)

        let dstBack = cal.date(from: DateComponents(year: 2026, month: 10, day: 25, hour: 0, minute: 0))!
        XCTAssertEqual(PebbleDate.secondsUntilNextDay(now: dstBack, calendar: cal), 25 * 3600, accuracy: 0.01)
    }

    func testMonths() {
        let cal = londonCalendar
        XCTAssertEqual(PebbleDate.monthOf("2026-10-31"), "2026-10")
        XCTAssertEqual(PebbleDate.startOfMonth("2026-10"), "2026-10-01")
        XCTAssertEqual(PebbleDate.endOfMonth("2026-10", calendar: cal), "2026-10-31")
        XCTAssertEqual(PebbleDate.endOfMonth("2026-11", calendar: cal), "2026-11-30")
        XCTAssertEqual(PebbleDate.endOfMonth("2026-02", calendar: cal), "2026-02-28")
        XCTAssertEqual(PebbleDate.endOfMonth("2028-02", calendar: cal), "2028-02-29")
        XCTAssertEqual(PebbleDate.endOfMonth("2026-12", calendar: cal), "2026-12-31")
        XCTAssertEqual(PebbleDate.endOfMonth("2026-03", calendar: cal), "2026-03-31")

        XCTAssertEqual(PebbleDate.addMonths("2026-10", by: -1, calendar: cal), "2026-09")
        XCTAssertEqual(PebbleDate.addMonths("2026-01", by: -1, calendar: cal), "2025-12")
        XCTAssertEqual(PebbleDate.addMonths("2026-12", by: 1, calendar: cal), "2027-01")
        XCTAssertEqual(PebbleDate.addMonths("2026-10", by: -14, calendar: cal), "2025-08")

        XCTAssertTrue(PebbleDate.isCurrentMonth("2026-10", today: "2026-10-31"))
        XCTAssertFalse(PebbleDate.isCurrentMonth("2026-09", today: "2026-10-31"))
        XCTAssertEqual(PebbleDate.relativeMonthName("2026-10", today: "2026-10-31", calendar: cal), "This month")
        XCTAssertEqual(PebbleDate.relativeMonthName("2026-09", today: "2026-10-01", calendar: cal), "Last month")
        XCTAssertEqual(PebbleDate.relativeMonthName("2025-12", today: "2026-01-15", calendar: cal), "Last month")
        XCTAssertNil(PebbleDate.relativeMonthName("2026-08", today: "2026-10-31", calendar: cal))

        XCTAssertEqual(PebbleDate.formatMonth("2026-10", locale: Locale(identifier: "en_US"), calendar: cal), "October 2026")
    }

    func testIsValidISODate() {
        let cal = londonCalendar
        XCTAssertTrue(PebbleDate.isValidISODate("2026-10-31", calendar: cal))
        XCTAssertTrue(PebbleDate.isValidISODate("2028-02-29", calendar: cal))
        XCTAssertFalse(PebbleDate.isValidISODate("2026-02-29", calendar: cal))
        XCTAssertFalse(PebbleDate.isValidISODate("2026-02-30", calendar: cal))
        XCTAssertFalse(PebbleDate.isValidISODate("2026-13-01", calendar: cal))
        XCTAssertFalse(PebbleDate.isValidISODate("2026-1-01", calendar: cal))
        XCTAssertFalse(PebbleDate.isValidISODate("2026-10-31T00:00", calendar: cal))
    }
}
