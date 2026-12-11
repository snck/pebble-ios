import Foundation
import Observation

struct CategoryCollections: Equatable, Sendable {
    let active: [Category]
    let archived: [Category]
    let byId: [String: Category]

    static let empty = CategoryCollections(active: [], archived: [], byId: [:])
}

/// Observable application state coordinating PebbleRepository with SwiftUI views.
/// Keeps per-tab place (selectedDate, reportMonth, includeFixed) while switching tabs.
@Observable
@MainActor
final class PebbleStore {
    private static let includeFixedKey = "pebble.report.includeFixed"

    private let repo: PebbleRepository
    private let userDefaults: UserDefaults
    private var midnightTask: Task<Void, Never>?

    private(set) var today: String
    var selectedDate: String {
        didSet {
            if oldValue != selectedDate { reloadWeekData() }
        }
    }
    var reportMonth: String {
        didSet {
            if oldValue != reportMonth {
                reportVisibility.reset()
                reloadReportData()
            }
        }
    }
    /// Persisted report filter preference; off by default for first-time users.
    var includeFixed: Bool {
        didSet {
            if oldValue != includeFixed {
                userDefaults.set(includeFixed, forKey: Self.includeFixedKey)
                let visibleIds = Set(
                    ReportEngine.computeReport(
                        expenses: monthExpenses,
                        categoriesById: categories.byId,
                        includeFixed: includeFixed
                    ).rows.map(\.category.id)
                )
                reportVisibility.applyFilterChange(visibleCategoryIds: visibleIds)
            }
        }
    }
    /// Session-only disclosure state for monetary amounts on the Report screen.
    private(set) var reportVisibility = ReportVisibilityState()

    private(set) var categories: CategoryCollections = .empty
    private(set) var settings: AppSettings = AppSettings(currency: "USD")
    private(set) var weekExpenses: [Expense] = []
    private(set) var weekNoSpendDates: Set<String> = []
    private(set) var monthExpenses: [Expense] = []
    private(set) var previousMonthExpenses: [Expense] = []

    var weekStart: String {
        PebbleDate.startOfWeek(selectedDate)
    }

    init(repo: PebbleRepository, now: Date = Date(), userDefaults: UserDefaults = .standard) {
        self.repo = repo
        self.userDefaults = userDefaults
        let initialToday = PebbleDate.todayISO(now: now)
        self.today = initialToday
        self.selectedDate = initialToday
        self.reportMonth = PebbleDate.monthOf(initialToday)
        self.includeFixed = userDefaults.bool(forKey: Self.includeFixedKey)

        try? repo.seedIfNeeded()
        reloadAll()
        scheduleMidnightRefresh()
    }

    // MARK: - Today tracking

    func refreshTodayIfNeeded(now: Date = Date()) {
        let nextToday = PebbleDate.todayISO(now: now)
        if nextToday != today {
            let prevToday = today
            today = nextToday
            if selectedDate == prevToday {
                selectedDate = nextToday
            }
            if reportMonth == PebbleDate.monthOf(prevToday) {
                reportMonth = PebbleDate.monthOf(nextToday)
            }
        }
        scheduleMidnightRefresh()
    }

    private func scheduleMidnightRefresh() {
        midnightTask?.cancel()
        let delay = PebbleDate.secondsUntilNextDay() + 1.0
        midnightTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            guard !Task.isCancelled else { return }
            self?.refreshTodayIfNeeded()
        }
    }

    // MARK: - Reloading

    func reloadAll() {
        if let allCategories = try? repo.listCategories() {
            categories = CategoryCollections(
                active: allCategories.filter { !$0.archived },
                archived: allCategories.filter(\.archived),
                byId: Dictionary(uniqueKeysWithValues: allCategories.map { ($0.id, $0) })
            )
        }
        if let currentSettings = try? repo.getSettings() {
            settings = currentSettings
        }
        reloadWeekData()
        reloadReportData()
    }

    private func reloadWeekData() {
        let start = weekStart
        let end = PebbleDate.weekEnd(weekStart: start)
        weekExpenses = (try? repo.listExpensesBetween(start: start, end: end)) ?? []
        let marks = (try? repo.listNoSpendBetween(start: start, end: end)) ?? []
        weekNoSpendDates = Set(marks.map(\.date))
    }

    private func reloadReportData() {
        monthExpenses = (try? repo.listExpensesBetween(
            start: PebbleDate.startOfMonth(reportMonth),
            end: PebbleDate.endOfMonth(reportMonth)
        )) ?? []
        let prev = PebbleDate.addMonths(reportMonth, by: -1)
        previousMonthExpenses = (try? repo.listExpensesBetween(
            start: PebbleDate.startOfMonth(prev),
            end: PebbleDate.endOfMonth(prev)
        )) ?? []
    }

    // MARK: - Report visibility

    func toggleReportCategoryAmount(id: String) {
        reportVisibility.toggleCategory(id)
    }

    func toggleReportMonthlyTotal() {
        reportVisibility.toggleMonthlyTotal()
    }

    func resetReportVisibility() {
        reportVisibility.reset()
    }

    // MARK: - Expense actions

    func saveExpense(_ input: ExpenseInput, editingId: String?) {
        if let editingId {
            try? repo.updateExpense(id: editingId, input: input)
        } else {
            _ = try? repo.addExpense(input)
        }
        selectedDate = input.date
        reloadWeekData()
        reloadReportData()
    }

    func deleteExpense(id: String) -> Expense? {
        let deleted = try? repo.deleteExpense(id: id)
        reloadWeekData()
        reloadReportData()
        return deleted
    }

    func restoreExpense(_ expense: Expense) {
        try? repo.restoreExpense(expense)
        selectedDate = expense.date
        reloadWeekData()
        reloadReportData()
    }

    // MARK: - No-spend actions

    func markNoSpend(date: String) {
        _ = try? repo.markNoSpend(date: date, today: today)
        reloadWeekData()
    }

    func unmarkNoSpend(date: String) {
        try? repo.unmarkNoSpend(date: date)
        reloadWeekData()
    }

    // MARK: - Category actions

    func addCategory(_ input: CategoryInput) -> CategoryError? {
        let error = (try? repo.addCategory(input)) ?? nil
        reloadAll()
        return error
    }

    func updateCategory(id: String, input: CategoryInput) -> CategoryError? {
        let error = (try? repo.updateCategory(id: id, input: input)) ?? nil
        reloadAll()
        return error
    }

    func archiveCategory(id: String) -> CategoryError? {
        let error = (try? repo.archiveCategory(id: id)) ?? nil
        reloadAll()
        return error
    }

    func restoreCategory(id: String) -> CategoryError? {
        let error = (try? repo.restoreCategory(id: id)) ?? nil
        reloadAll()
        return error
    }

    func moveCategories(fromOffsets source: IndexSet, toOffset destination: Int) {
        try? repo.moveCategories(fromOffsets: source, toOffset: destination)
        reloadAll()
    }

    // MARK: - Settings & backup

    func setCurrency(_ currency: String) {
        try? repo.setCurrency(currency)
        reloadAll()
    }

    func exportBackupData() -> BackupData? {
        try? repo.exportAll()
    }

    func replaceAll(with data: BackupData) throws {
        try repo.replaceAll(data)
        reloadAll()
    }
}
