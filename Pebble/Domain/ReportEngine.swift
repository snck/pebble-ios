import Foundation

/// Report maths: each category's *share* of spending.
/// Per-category sums are computed internally only to derive shares;
/// nothing returned carries an amount, so no total can end up on screen.
struct ReportRow: Identifiable, Equatable, Sendable {
    var id: String { category.id }
    let category: Category
    /// Whole percent; rows' percents always add up to exactly 100.
    let percent: Int
    /// What to display: "45%", or "<1%" for a non-zero share that rounds to 0.
    let label: String
    /// Exact share in 0...1, for drawing the proportional bar.
    let fraction: Double
}

struct Report: Equatable, Sendable {
    /// Largest share first. Empty when nothing is included.
    let rows: [ReportRow]
    /// Expenses the chart is based on.
    let expenseCount: Int
    /// Expenses left out because their category is fixed and fixed costs are hidden.
    let hiddenFixedCount: Int
}

/// Opt-in monetary totals for the Report screen. Computed separately from `Report`
/// so amounts are only calculated and displayed when the user explicitly chooses to view them.
struct ReportTotals: Equatable, Sendable {
    let totalAmount: Int64
    let byCategoryId: [String: Int64]
}

/// Temporary, session-only visibility state for monetary amounts on the Report screen.
/// Never persisted across sessions.
struct ReportVisibilityState: Equatable, Sendable {
    private(set) var revealedCategoryIds: Set<String> = []
    private(set) var isMonthlyTotalRevealed: Bool = false

    var hasAnyRevealed: Bool {
        !revealedCategoryIds.isEmpty || isMonthlyTotalRevealed
    }

    mutating func toggleCategory(_ categoryId: String) {
        if revealedCategoryIds.contains(categoryId) {
            revealedCategoryIds.remove(categoryId)
        } else {
            revealedCategoryIds.insert(categoryId)
        }
    }

    mutating func toggleMonthlyTotal() {
        isMonthlyTotalRevealed.toggle()
    }

    /// Discards revealed state for categories no longer visible, and preserves
    /// monthly total visibility unless the filter leaves no visible categories.
    mutating func applyFilterChange(visibleCategoryIds: Set<String>) {
        revealedCategoryIds.formIntersection(visibleCategoryIds)
        if visibleCategoryIds.isEmpty {
            isMonthlyTotalRevealed = false
        }
    }

    mutating func reset() {
        revealedCategoryIds.removeAll()
        isMonthlyTotalRevealed = false
    }
}

enum ReportEngine {
    private static func unknownCategory(id: String) -> Category {
        Category(
            id: id,
            name: "Uncategorized",
            emoji: nil,
            isFixed: false,
            order: Int.max,
            archived: true
        )
    }

    /// Rounds shares to whole percents that add up to exactly `total`, by flooring
    /// each and giving leftover points to the largest remainders (ties go to the earlier item).
    static func largestRemainder(_ values: [Int64], total: Int = 100) -> [Int] {
        let sum = values.reduce(Int64(0), +)
        guard sum > 0 else { return Array(repeating: 0, count: values.count) }
        let sumDouble = Double(sum)
        let exact = values.map { (Double($0) / sumDouble) * Double(total) }
        var floored = exact.map { Int(floor($0)) }
        var leftover = total - floored.reduce(0, +)

        let byRemainder = exact.enumerated()
            .map { (index: $0.offset, remainder: $0.element - floor($0.element)) }
            .sorted { a, b in
                if a.remainder != b.remainder { return a.remainder > b.remainder }
                return a.index < b.index
            }

        for item in byRemainder {
            if leftover <= 0 { break }
            floored[item.index] += 1
            leftover -= 1
        }
        return floored
    }

    static func computeReport(
        expenses: [Expense],
        categoriesById: [String: Category],
        includeFixed: Bool
    ) -> Report {
        var byCategory: [String: (category: Category, value: Int64)] = [:]
        var expenseCount = 0
        var hiddenFixedCount = 0

        for expense in expenses {
            let category = categoriesById[expense.categoryId] ?? unknownCategory(id: expense.categoryId)
            if category.isFixed && !includeFixed {
                hiddenFixedCount += 1
                continue
            }
            expenseCount += 1
            if var entry = byCategory[category.id] {
                entry.value += expense.amount
                byCategory[category.id] = entry
            } else {
                byCategory[category.id] = (category, expense.amount)
            }
        }

        let sorted = byCategory.values.sorted { a, b in
            if a.value != b.value { return a.value > b.value }
            return a.category.order < b.category.order
        }
        let sum = sorted.reduce(Int64(0)) { $0 + $1.value }
        let percents = largestRemainder(sorted.map(\.value))

        let rows: [ReportRow] = sorted.enumerated().map { idx, entry in
            let percent = percents[idx]
            return ReportRow(
                category: entry.category,
                percent: percent,
                label: percent == 0 ? "<1%" : "\(percent)%",
                fraction: sum > 0 ? Double(entry.value) / Double(sum) : 0
            )
        }

        return Report(rows: rows, expenseCount: expenseCount, hiddenFixedCount: hiddenFixedCount)
    }

    /// "vs last month" notes per category id, comparing the displayed percentages:
    /// "up from 32%", "down from 50%", "same as last month" or "new this month".
    /// Empty when last month has no data under the same settings.
    static func compareShares(current: Report, previous: Report) -> [String: String] {
        guard !previous.rows.isEmpty else { return [:] }
        let before = Dictionary(uniqueKeysWithValues: previous.rows.map { ($0.category.id, $0) })
        var notes: [String: String] = [:]
        for row in current.rows {
            let id = row.category.id
            guard let prev = before[id] else {
                notes[id] = "new this month"
                continue
            }
            if prev.percent == row.percent {
                notes[id] = "same as last month"
            } else {
                let direction = row.percent > prev.percent ? "up" : "down"
                notes[id] = "\(direction) from \(prev.label)"
            }
        }
        return notes
    }

    /// Computes total and per-category amounts in minor units for the same expense set
    /// included in `computeReport` (respecting `includeFixed`).
    static func computeTotals(
        expenses: [Expense],
        categoriesById: [String: Category],
        includeFixed: Bool
    ) -> ReportTotals {
        var total: Int64 = 0
        var byCategory: [String: Int64] = [:]

        for expense in expenses {
            let category = categoriesById[expense.categoryId] ?? unknownCategory(id: expense.categoryId)
            if category.isFixed && !includeFixed {
                continue
            }
            total += expense.amount
            byCategory[category.id, default: 0] += expense.amount
        }

        return ReportTotals(totalAmount: total, byCategoryId: byCategory)
    }
}
