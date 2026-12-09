import Foundation
import SwiftData

/// The single data-access gateway. Views and stores go through these functions
/// and never touch SwiftData directly.
@MainActor
final class PebbleRepository {
    private let context: ModelContext

    init(container: ModelContainer) {
        self.context = ModelContext(container)
        self.context.autosaveEnabled = false
    }

    // MARK: - Seeding

    func seedIfNeeded(localeIdentifier: String = Locale.current.identifier) throws {
        let catCount = try context.fetchCount(FetchDescriptor<CategoryRecord>())
        if catCount == 0 {
            for (index, starter) in StarterCategory.all.enumerated() {
                context.insert(
                    CategoryRecord(
                        id: UUID().uuidString.lowercased(),
                        name: starter.name,
                        emoji: starter.emoji,
                        isFixed: starter.isFixed,
                        order: index,
                        archived: false
                    )
                )
            }
        }

        let settingsCount = try context.fetchCount(FetchDescriptor<SettingsRecord>())
        if settingsCount == 0 {
            context.insert(
                SettingsRecord(
                    key: "app",
                    currency: Currencies.defaultCurrency(localeIdentifier: localeIdentifier)
                )
            )
        }

        if context.hasChanges {
            try context.save()
        }
    }

    // MARK: - Categories

    func listCategories() throws -> [Category] {
        var descriptor = FetchDescriptor<CategoryRecord>(sortBy: [SortDescriptor(\.order, order: .forward)])
        descriptor.includePendingChanges = true
        return try context.fetch(descriptor).map { $0.toDomain() }
    }

    @discardableResult
    func addCategory(_ input: CategoryInput) throws -> CategoryError? {
        let all = try listCategories()
        let name = CategoryRules.normalizeCategoryName(input.name)
        if let error = CategoryRules.validateCategoryName(name, categories: all) {
            return error
        }
        let emoji = normalizeOptional(input.emoji)
        context.insert(
            CategoryRecord(
                id: UUID().uuidString.lowercased(),
                name: name,
                emoji: emoji,
                isFixed: input.isFixed,
                order: CategoryRules.nextOrder(all),
                archived: false
            )
        )
        try context.save()
        return nil
    }

    @discardableResult
    func updateCategory(id: String, input: CategoryInput) throws -> CategoryError? {
        let all = try listCategories()
        let name = CategoryRules.normalizeCategoryName(input.name)
        if let error = CategoryRules.validateCategoryName(name, categories: all, exceptId: id) {
            return error
        }
        guard let record = try fetchCategoryRecord(id: id) else { return nil }
        record.name = name
        record.emoji = normalizeOptional(input.emoji)
        record.isFixed = input.isFixed
        try context.save()
        return nil
    }

    @discardableResult
    func archiveCategory(id: String) throws -> CategoryError? {
        let all = try listCategories()
        let active = all.filter { !$0.archived }
        if active.count <= 1 && active.contains(where: { $0.id == id }) {
            return .lastActive
        }
        guard let record = try fetchCategoryRecord(id: id) else { return nil }
        record.archived = true
        try context.save()
        return nil
    }

    /// Brings an archived category back, at the end of the list.
    @discardableResult
    func restoreCategory(id: String) throws -> CategoryError? {
        let all = try listCategories()
        guard let category = all.first(where: { $0.id == id }) else { return nil }
        if let error = CategoryRules.validateCategoryName(category.name, categories: all, exceptId: id) {
            return error
        }
        guard let record = try fetchCategoryRecord(id: id) else { return nil }
        record.archived = false
        record.order = CategoryRules.nextOrder(all)
        try context.save()
        return nil
    }

    /// Reorders active categories from `source` offsets to `destination` offset,
    /// leaving archived categories' order intact.
    func moveCategories(fromOffsets source: IndexSet, toOffset destination: Int) throws {
        var descriptor = FetchDescriptor<CategoryRecord>(sortBy: [SortDescriptor(\.order, order: .forward)])
        descriptor.includePendingChanges = true
        let all = try context.fetch(descriptor)
        var active = all.filter { !$0.archived }
        guard !active.isEmpty else { return }

        let validIndices = source.filter { active.indices.contains($0) }.sorted()
        guard !validIndices.isEmpty else { return }

        let originalIds = active.map(\.id)
        let originalOrders = active.map(\.order)
        let clampedDestination = min(max(destination, 0), active.count)

        let moving = validIndices.map { active[$0] }
        let removedBefore = validIndices.filter { $0 < clampedDestination }.count
        let validSet = Set(validIndices)
        active = active.enumerated().compactMap { validSet.contains($0.offset) ? nil : $0.element }
        active.insert(contentsOf: moving, at: clampedDestination - removedBefore)

        guard active.map(\.id) != originalIds else { return }

        // Reuse the active categories' existing sorted order slots when unique so archived
        // categories keep their exact order values untouched; fall back to compact slots if
        // an imported backup had duplicate order numbers.
        if Set(originalOrders).count == originalOrders.count {
            for (record, slot) in zip(active, originalOrders) {
                record.order = slot
            }
        } else {
            let archived = all.filter(\.archived)
            for (index, record) in active.enumerated() {
                record.order = index
            }
            for (offset, record) in archived.enumerated() {
                record.order = active.count + offset
            }
        }

        try context.save()
    }

    // MARK: - Expenses

    func listExpensesBetween(start: String, end: String) throws -> [Expense] {
        let startDate = start
        let endDate = end
        let descriptor = FetchDescriptor<ExpenseRecord>(
            predicate: #Predicate { $0.date >= startDate && $0.date <= endDate }
        )
        return try context.fetch(descriptor).map { $0.toDomain() }
    }

    func getExpense(id: String) throws -> Expense? {
        try fetchExpenseRecord(id: id)?.toDomain()
    }

    @discardableResult
    func addExpense(_ input: ExpenseInput, now: Date = Date()) throws -> Expense {
        let ts = epochMs(now)
        let record = ExpenseRecord(
            id: UUID().uuidString.lowercased(),
            amount: input.amount,
            categoryId: input.categoryId,
            date: input.date,
            note: normalizeOptional(input.note),
            createdAt: ts,
            updatedAt: ts
        )
        context.insert(record)
        try deleteNoSpendRecord(date: input.date)
        try context.save()
        return record.toDomain()
    }

    func updateExpense(id: String, input: ExpenseInput, now: Date = Date()) throws {
        guard let record = try fetchExpenseRecord(id: id) else { return }
        record.amount = input.amount
        record.categoryId = input.categoryId
        record.date = input.date
        record.note = normalizeOptional(input.note)
        record.updatedAt = epochMs(now)
        try deleteNoSpendRecord(date: input.date)
        try context.save()
    }

    /// Deletes and returns the expense so the caller can offer undo.
    @discardableResult
    func deleteExpense(id: String) throws -> Expense? {
        guard let record = try fetchExpenseRecord(id: id) else { return nil }
        let snapshot = record.toDomain()
        context.delete(record)
        try context.save()
        return snapshot
    }

    /// Undo for `deleteExpense`: puts the exact record back and clears any no-spend mark on that date.
    func restoreExpense(_ expense: Expense) throws {
        if let existing = try fetchExpenseRecord(id: expense.id) {
            existing.amount = expense.amount
            existing.categoryId = expense.categoryId
            existing.date = expense.date
            existing.note = expense.note
            existing.createdAt = expense.createdAt
            existing.updatedAt = expense.updatedAt
        } else {
            context.insert(
                ExpenseRecord(
                    id: expense.id,
                    amount: expense.amount,
                    categoryId: expense.categoryId,
                    date: expense.date,
                    note: expense.note,
                    createdAt: expense.createdAt,
                    updatedAt: expense.updatedAt
                )
            )
        }
        try deleteNoSpendRecord(date: expense.date)
        try context.save()
    }

    // MARK: - No-spend days

    func listNoSpendBetween(start: String, end: String) throws -> [NoSpendDay] {
        let startDate = start
        let endDate = end
        let descriptor = FetchDescriptor<NoSpendDayRecord>(
            predicate: #Predicate { $0.date >= startDate && $0.date <= endDate }
        )
        return try context.fetch(descriptor).map { $0.toDomain() }
    }

    func isNoSpend(date: String) throws -> Bool {
        try fetchNoSpendRecord(date: date) != nil
    }

    /// Returns false, without marking, for a future day or a day with expenses.
    @discardableResult
    func markNoSpend(date: String, today: String) throws -> Bool {
        if PebbleDate.isFuture(date, today: today) { return false }
        let targetDate = date
        let expenseCount = try context.fetchCount(
            FetchDescriptor<ExpenseRecord>(predicate: #Predicate { $0.date == targetDate })
        )
        if expenseCount > 0 { return false }

        if try fetchNoSpendRecord(date: date) == nil {
            context.insert(NoSpendDayRecord(date: date))
            try context.save()
        }
        return true
    }

    func unmarkNoSpend(date: String) throws {
        try deleteNoSpendRecord(date: date)
        if context.hasChanges {
            try context.save()
        }
    }

    // MARK: - Settings

    func getSettings() throws -> AppSettings {
        if let row = try fetchSettingsRecord() {
            return AppSettings(currency: row.currency)
        }
        return AppSettings(currency: Currencies.defaultCurrency())
    }

    /// Changes the display currency. Amounts aren't converted; they keep the numbers
    /// the user typed, so when decimal digits change, stored minor units are rescaled.
    func setCurrency(_ currency: String) throws {
        let existing = try fetchSettingsRecord()
        let from = existing?.currency ?? Currencies.defaultCurrency()
        if from == currency { return }

        let fromDigits = Money.fractionDigits(for: from)
        let toDigits = Money.fractionDigits(for: currency)
        if fromDigits != toDigits {
            let expenses = try context.fetch(FetchDescriptor<ExpenseRecord>())
            for expense in expenses {
                expense.amount = Money.rescaleMinor(expense.amount, fromDigits: fromDigits, toDigits: toDigits)
            }
        }

        if let existing {
            existing.currency = currency
        } else {
            context.insert(SettingsRecord(key: "app", currency: currency))
        }
        try context.save()
    }

    // MARK: - Backup

    func exportAll() throws -> BackupData {
        let expenses = try context.fetch(FetchDescriptor<ExpenseRecord>()).map { $0.toDomain() }
        let categories = try listCategories()
        let noSpendDays = try context.fetch(FetchDescriptor<NoSpendDayRecord>()).map { $0.toDomain() }
        let settings = try getSettings()
        return BackupData(
            expenses: expenses,
            categories: categories,
            noSpendDays: noSpendDays,
            settings: settings
        )
    }

    /// Replaces everything with a (validated) backup.
    func replaceAll(_ data: BackupData) throws {
        for rec in try context.fetch(FetchDescriptor<ExpenseRecord>()) { context.delete(rec) }
        for rec in try context.fetch(FetchDescriptor<CategoryRecord>()) { context.delete(rec) }
        for rec in try context.fetch(FetchDescriptor<NoSpendDayRecord>()) { context.delete(rec) }
        for rec in try context.fetch(FetchDescriptor<SettingsRecord>()) { context.delete(rec) }
        context.processPendingChanges()

        for c in data.categories {
            context.insert(
                CategoryRecord(
                    id: c.id,
                    name: c.name,
                    emoji: c.emoji,
                    isFixed: c.isFixed,
                    order: c.order,
                    archived: c.archived
                )
            )
        }
        for e in data.expenses {
            context.insert(
                ExpenseRecord(
                    id: e.id,
                    amount: e.amount,
                    categoryId: e.categoryId,
                    date: e.date,
                    note: e.note,
                    createdAt: e.createdAt,
                    updatedAt: e.updatedAt
                )
            )
        }
        for d in data.noSpendDays {
            context.insert(NoSpendDayRecord(date: d.date))
        }
        context.insert(SettingsRecord(key: "app", currency: data.settings.currency))

        do {
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }

    // MARK: - Private helpers

    private func fetchExpenseRecord(id: String) throws -> ExpenseRecord? {
        let targetId = id
        var descriptor = FetchDescriptor<ExpenseRecord>(predicate: #Predicate { $0.id == targetId })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    private func fetchCategoryRecord(id: String) throws -> CategoryRecord? {
        let targetId = id
        var descriptor = FetchDescriptor<CategoryRecord>(predicate: #Predicate { $0.id == targetId })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    private func fetchNoSpendRecord(date: String) throws -> NoSpendDayRecord? {
        let targetDate = date
        var descriptor = FetchDescriptor<NoSpendDayRecord>(predicate: #Predicate { $0.date == targetDate })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    private func deleteNoSpendRecord(date: String) throws {
        if let rec = try fetchNoSpendRecord(date: date) {
            context.delete(rec)
        }
    }

    private func fetchSettingsRecord() throws -> SettingsRecord? {
        let targetKey = "app"
        var descriptor = FetchDescriptor<SettingsRecord>(predicate: #Predicate { $0.key == targetKey })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    private func normalizeOptional(_ value: String?) -> String? {
        guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else {
            return nil
        }
        return trimmed
    }

    private func epochMs(_ date: Date) -> Int64 {
        Int64((date.timeIntervalSince1970 * 1000).rounded())
    }
}
