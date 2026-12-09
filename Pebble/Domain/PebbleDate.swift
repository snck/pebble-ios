import Foundation

/// All date and month logic lives here.
/// Dates in the data model are local calendar dates stored as `YYYY-MM-DD` strings;
/// `Date` objects only exist transiently inside this module and for display formatting.
enum PebbleDate {
    static func gregorianCalendar(timeZone: TimeZone = .current) -> Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        cal.firstWeekday = 2 // Monday
        return cal
    }

    static func toISO(_ date: Date, calendar: Calendar = gregorianCalendar()) -> String {
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        guard let y = comps.year, let m = comps.month, let d = comps.day else {
            preconditionFailure("Unable to extract Y/M/D components from Date")
        }
        return String(format: "%04d-%02d-%02d", y, m, d)
    }

    /// Parses a `YYYY-MM-DD` string into local noon, so adding days never lands on a DST gap.
    static func fromISO(_ iso: String, calendar: Calendar = gregorianCalendar()) -> Date? {
        guard let (year, month, day) = parseYMD(iso) else { return nil }
        var comps = DateComponents()
        comps.calendar = calendar
        comps.timeZone = calendar.timeZone
        comps.year = year
        comps.month = month
        comps.day = day
        comps.hour = 12
        comps.minute = 0
        comps.second = 0
        guard let date = calendar.date(from: comps) else { return nil }
        // Verify round-trip so nonexistent dates like 2026-02-30 fail.
        return toISO(date, calendar: calendar) == iso ? date : nil
    }

    /// True for a `YYYY-MM-DD` string naming a real calendar date (not 2026-02-30).
    static func isValidISODate(_ value: String, calendar: Calendar = gregorianCalendar()) -> Bool {
        fromISO(value, calendar: calendar) != nil
    }

    static func todayISO(now: Date = Date(), calendar: Calendar = gregorianCalendar()) -> String {
        toISO(now, calendar: calendar)
    }

    static func addDays(_ iso: String, by n: Int, calendar: Calendar = gregorianCalendar()) -> String {
        guard let base = fromISO(iso, calendar: calendar),
              let shifted = calendar.date(byAdding: .day, value: n, to: base)
        else {
            preconditionFailure("Invalid ISO date: \(iso)")
        }
        return toISO(shifted, calendar: calendar)
    }

    /// Monday of the week containing `iso`.
    static func startOfWeek(_ iso: String, calendar: Calendar = gregorianCalendar()) -> String {
        guard let date = fromISO(iso, calendar: calendar) else {
            preconditionFailure("Invalid ISO date: \(iso)")
        }
        // Foundation weekday: Sunday = 1, Monday = 2, ..., Saturday = 7.
        // Convert so Monday = 0, ..., Sunday = 6.
        let weekday = calendar.component(.weekday, from: date)
        let offset = (weekday + 5) % 7
        return addDays(iso, by: -offset, calendar: calendar)
    }

    /// The 7 dates of the week starting at `weekStart`, Monday first.
    static func weekDays(weekStart: String, calendar: Calendar = gregorianCalendar()) -> [String] {
        (0..<7).map { addDays(weekStart, by: $0, calendar: calendar) }
    }

    static func weekEnd(weekStart: String, calendar: Calendar = gregorianCalendar()) -> String {
        addDays(weekStart, by: 6, calendar: calendar)
    }

    static func isInWeek(_ iso: String, weekStart: String, calendar: Calendar = gregorianCalendar()) -> Bool {
        iso >= weekStart && iso <= weekEnd(weekStart: weekStart, calendar: calendar)
    }

    static func isFuture(_ iso: String, today: String) -> Bool {
        iso > today
    }

    static func isCurrentWeek(_ weekStart: String, today: String, calendar: Calendar = gregorianCalendar()) -> Bool {
        weekStart == startOfWeek(today, calendar: calendar)
    }

    /// The same weekday `weeks` weeks away, moved back to `today` if that's in the future.
    static func shiftWeeks(_ iso: String, weeks: Int, today: String, calendar: Calendar = gregorianCalendar()) -> String {
        let shifted = addDays(iso, by: weeks * 7, calendar: calendar)
        return isFuture(shifted, today: today) ? today : shifted
    }

    /// Time interval until the next local midnight (handles 23h/25h DST days).
    static func secondsUntilNextDay(now: Date = Date(), calendar: Calendar = gregorianCalendar()) -> TimeInterval {
        let startOfToday = calendar.startOfDay(for: now)
        guard let nextMidnight = calendar.date(byAdding: .day, value: 1, to: startOfToday) else {
            return 60 * 60
        }
        return max(1, nextMidnight.timeIntervalSince(now))
    }

    static func relativeDayName(_ iso: String, today: String, calendar: Calendar = gregorianCalendar()) -> String? {
        if iso == today { return "Today" }
        if iso == addDays(today, by: -1, calendar: calendar) { return "Yesterday" }
        return nil
    }

    static func relativeWeekName(_ weekStart: String, today: String, calendar: Calendar = gregorianCalendar()) -> String? {
        let current = startOfWeek(today, calendar: calendar)
        if weekStart == current { return "This week" }
        if weekStart == addDays(current, by: -7, calendar: calendar) { return "Last week" }
        return nil
    }

    // MARK: - Months (`YYYY-MM`)

    static func monthOf(_ iso: String) -> String {
        String(iso.prefix(7))
    }

    static func startOfMonth(_ month: String) -> String {
        "\(month)-01"
    }

    static func endOfMonth(_ month: String, calendar: Calendar = gregorianCalendar()) -> String {
        guard let first = fromISO(startOfMonth(month), calendar: calendar),
              let nextMonth = calendar.date(byAdding: .month, value: 1, to: first),
              let lastDay = calendar.date(byAdding: .day, value: -1, to: nextMonth)
        else {
            preconditionFailure("Invalid month: \(month)")
        }
        return toISO(lastDay, calendar: calendar)
    }

    static func addMonths(_ month: String, by n: Int, calendar: Calendar = gregorianCalendar()) -> String {
        guard let first = fromISO(startOfMonth(month), calendar: calendar),
              let shifted = calendar.date(byAdding: .month, value: n, to: first)
        else {
            preconditionFailure("Invalid month: \(month)")
        }
        return monthOf(toISO(shifted, calendar: calendar))
    }

    static func isCurrentMonth(_ month: String, today: String) -> Bool {
        month == monthOf(today)
    }

    static func relativeMonthName(_ month: String, today: String, calendar: Calendar = gregorianCalendar()) -> String? {
        let current = monthOf(today)
        if month == current { return "This month" }
        if month == addMonths(current, by: -1, calendar: calendar) { return "Last month" }
        return nil
    }

    // MARK: - Display formatting

    static func formatDate(
        _ iso: String,
        template: String,
        locale: Locale = .current,
        calendar: Calendar = gregorianCalendar()
    ) -> String {
        guard let date = fromISO(iso, calendar: calendar) else { return iso }
        let df = DateFormatter()
        df.calendar = calendar
        df.timeZone = calendar.timeZone
        df.locale = locale
        df.setLocalizedDateFormatFromTemplate(template)
        return df.string(from: date)
    }

    /// e.g. "October 2026".
    static func formatMonth(
        _ month: String,
        locale: Locale = .current,
        calendar: Calendar = gregorianCalendar()
    ) -> String {
        formatDate(startOfMonth(month), template: "MMMM yyyy", locale: locale, calendar: calendar)
    }

    /// e.g. "27 Oct – 2 Nov".
    static func formatWeekRange(
        weekStart: String,
        locale: Locale = .current,
        calendar: Calendar = gregorianCalendar()
    ) -> String {
        let end = weekEnd(weekStart: weekStart, calendar: calendar)
        guard let startDate = fromISO(weekStart, calendar: calendar),
              let endDate = fromISO(end, calendar: calendar)
        else {
            return "\(weekStart) – \(end)"
        }
        let formatter = DateIntervalFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = locale
        formatter.dateTemplate = "d MMM"
        return formatter.string(from: startDate, to: endDate)
    }

    static func formatWeekdayNarrow(
        _ iso: String,
        locale: Locale = .current,
        calendar: Calendar = gregorianCalendar()
    ) -> String {
        formatDate(iso, template: "EEEEE", locale: locale, calendar: calendar)
    }

    static func formatDayNumber(
        _ iso: String,
        locale: Locale = .current,
        calendar: Calendar = gregorianCalendar()
    ) -> String {
        formatDate(iso, template: "d", locale: locale, calendar: calendar)
    }

    static func formatWeekdayLong(
        _ iso: String,
        locale: Locale = .current,
        calendar: Calendar = gregorianCalendar()
    ) -> String {
        formatDate(iso, template: "EEEE", locale: locale, calendar: calendar)
    }

    static func formatDayMonthShort(
        _ iso: String,
        locale: Locale = .current,
        calendar: Calendar = gregorianCalendar()
    ) -> String {
        formatDate(iso, template: "d MMM", locale: locale, calendar: calendar)
    }

    static func formatWeekdayDayMonthShort(
        _ iso: String,
        locale: Locale = .current,
        calendar: Calendar = gregorianCalendar()
    ) -> String {
        formatDate(iso, template: "EEE d MMM", locale: locale, calendar: calendar)
    }

    static func formatAccessibilityFullDate(
        _ iso: String,
        locale: Locale = .current,
        calendar: Calendar = gregorianCalendar()
    ) -> String {
        formatDate(iso, template: "EEEE d MMMM", locale: locale, calendar: calendar)
    }

    // MARK: - Private

    private static func parseYMD(_ iso: String) -> (Int, Int, Int)? {
        guard iso.utf8.count == 10 else { return nil }
        let bytes = Array(iso.utf8)
        guard bytes[4] == UInt8(ascii: "-"), bytes[7] == UInt8(ascii: "-") else { return nil }
        for idx in [0, 1, 2, 3, 5, 6, 8, 9] {
            guard bytes[idx] >= UInt8(ascii: "0"), bytes[idx] <= UInt8(ascii: "9") else { return nil }
        }
        guard let y = Int(iso.prefix(4)),
              let m = Int(iso.dropFirst(5).prefix(2)),
              let d = Int(iso.suffix(2))
        else { return nil }
        return (y, m, d)
    }
}
