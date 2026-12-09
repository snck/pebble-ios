import Foundation

/// What the calendar strip shows for a day. It reflects whether the day was
/// logged, never how much was spent. "Today" is a separate flag combined with
/// any of these states.
enum DayState: Equatable, Sendable {
    case future
    case logged
    case noSpend
    case unlogged

    var accessibilityLabel: String {
        switch self {
        case .future: return "upcoming"
        case .logged: return "logged"
        case .noSpend: return "no-spend day"
        case .unlogged: return "nothing logged"
        }
    }

    static func compute(
        date: String,
        today: String,
        hasExpenses: Bool,
        isNoSpend: Bool
    ) -> DayState {
        if PebbleDate.isFuture(date, today: today) { return .future }
        // The repository keeps these exclusive; if they ever disagree, expenses win.
        if hasExpenses { return .logged }
        if isNoSpend { return .noSpend }
        return .unlogged
    }
}
