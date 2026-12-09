import SwiftData
import XCTest
@testable import Pebble

@MainActor
final class PebbleRepositoryTests: XCTestCase {
    private var container: ModelContainer!
    private var repo: PebbleRepository!

    override func setUp() async throws {
        try await super.setUp()
        container = try PebbleModelContainer.make(inMemory: true)
        repo = PebbleRepository(container: container)
        try repo.seedIfNeeded(localeIdentifier: "en-US")
    }

    override func tearDown() async throws {
        repo = nil
        container = nil
        try await super.tearDown()
    }

    private func someCategoryId() throws -> String {
        guard let first = try repo.listCategories().first else {
            throw NSError(domain: "Test", code: 1)
        }
        return first.id
    }

    private func activeNames() throws -> [String] {
        try repo.listCategories().filter { !$0.archived }.map(\.name)
    }

    private func category(named name: String) throws -> Pebble.Category {
        try repo.listCategories().first(where: { $0.name == name })!
    }

    // MARK: - Seeding

    func testSeedingCreatesStarterCategoriesAndDefaultCurrency() throws {
        let categories = try repo.listCategories()
        XCTAssertEqual(categories.map(\.name), [
            "Food & drinks",
            "Transport",
            "Shopping",
            "Entertainment",
            "Health",
            "Bills & utilities",
            "Housing",
            "Other",
        ])
        XCTAssertEqual(categories.filter(\.isFixed).map(\.name), ["Bills & utilities", "Housing"])
        XCTAssertTrue(categories.allSatisfy { !$0.archived })

        let settings = try repo.getSettings()
        XCTAssertTrue(Currencies.isValidCurrencyCode(settings.currency))
    }

    // MARK: - Expenses

    func testAddUpdateDeleteRestoreExpenses() throws {
        let catId = try someCategoryId()
        let e = try repo.addExpense(ExpenseInput(amount: 1250, categoryId: catId, date: "2026-10-28", note: "  lunch "))
        XCTAssertEqual(e.id.count, 36)
        XCTAssertEqual(e.note, "lunch")
        XCTAssertEqual(e.createdAt, e.updatedAt)
        XCTAssertEqual(try repo.getExpense(id: e.id), e)

        let blankNote = try repo.addExpense(ExpenseInput(amount: 100, categoryId: catId, date: "2026-10-28", note: "  "))
        XCTAssertNil(blankNote.note)

        // Inclusive range query
        for date in ["2026-10-25", "2026-10-26", "2026-10-29", "2026-11-01", "2026-11-02"] {
            _ = try repo.addExpense(ExpenseInput(amount: 100, categoryId: catId, date: date, note: nil))
        }
        let week = try repo.listExpensesBetween(start: "2026-10-26", end: "2026-11-01")
        XCTAssertEqual(week.map(\.date).sorted(), ["2026-10-26", "2026-10-28", "2026-10-28", "2026-10-29", "2026-11-01"])

        // Update & clear note
        try repo.updateExpense(id: e.id, input: ExpenseInput(amount: 450, categoryId: catId, date: "2026-10-27", note: ""))
        let updated = try repo.getExpense(id: e.id)
        XCTAssertEqual(updated?.amount, 450)
        XCTAssertEqual(updated?.date, "2026-10-27")
        XCTAssertEqual(updated?.createdAt, e.createdAt)
        XCTAssertNil(updated?.note)

        // Delete & restore exact record
        let deleted = try repo.deleteExpense(id: e.id)
        XCTAssertEqual(deleted, updated)
        XCTAssertNil(try repo.getExpense(id: e.id))
        try repo.restoreExpense(deleted!)
        XCTAssertEqual(try repo.getExpense(id: e.id), updated)

        // Missing id returns nil
        XCTAssertNil(try repo.deleteExpense(id: "nope"))
    }

    // MARK: - No-spend days

    func testNoSpendDayRules() throws {
        let today = "2026-10-31"
        let catId = try someCategoryId()

        // Mark & unmark
        XCTAssertTrue(try repo.markNoSpend(date: "2026-10-29", today: today))
        XCTAssertTrue(try repo.isNoSpend(date: "2026-10-29"))
        try repo.unmarkNoSpend(date: "2026-10-29")
        XCTAssertFalse(try repo.isNoSpend(date: "2026-10-29"))

        // Today allowed, future rejected
        XCTAssertTrue(try repo.markNoSpend(date: today, today: today))
        XCTAssertFalse(try repo.markNoSpend(date: "2026-11-01", today: today))
        XCTAssertFalse(try repo.isNoSpend(date: "2026-11-01"))

        // Refuses day with expenses
        let e = try repo.addExpense(ExpenseInput(amount: 100, categoryId: catId, date: "2026-10-28", note: nil))
        XCTAssertFalse(try repo.markNoSpend(date: "2026-10-28", today: today))

        // Adding expense removes mark
        XCTAssertTrue(try repo.markNoSpend(date: "2026-10-27", today: today))
        _ = try repo.addExpense(ExpenseInput(amount: 100, categoryId: catId, date: "2026-10-27", note: nil))
        XCTAssertFalse(try repo.isNoSpend(date: "2026-10-27"))

        // Moving expense onto a no-spend day removes mark
        XCTAssertTrue(try repo.markNoSpend(date: "2026-10-26", today: today))
        XCTAssertTrue(try repo.markNoSpend(date: "2026-10-25", today: today))
        try repo.updateExpense(id: e.id, input: ExpenseInput(amount: 100, categoryId: catId, date: "2026-10-26", note: nil))
        XCTAssertFalse(try repo.isNoSpend(date: "2026-10-26"))
        XCTAssertTrue(try repo.isNoSpend(date: "2026-10-25"))

        // Deleting last expense does not mark day; restoring onto no-spend removes mark
        let deleted = try repo.deleteExpense(id: e.id)!
        XCTAssertFalse(try repo.isNoSpend(date: "2026-10-26"))
        XCTAssertTrue(try repo.markNoSpend(date: "2026-10-26", today: today))
        try repo.restoreExpense(deleted)
        XCTAssertFalse(try repo.isNoSpend(date: "2026-10-26"))

        // Range listing
        let range = try repo.listNoSpendBetween(start: "2026-10-25", end: "2026-10-31")
        XCTAssertEqual(range.map(\.date).sorted(), ["2026-10-25", "2026-10-31"])
    }

    // MARK: - Categories

    func testCategoryManagementAndInvariants() throws {
        // Add normalized
        XCTAssertNil(try repo.addCategory(CategoryInput(name: "  Pets  ", emoji: "🐶", isFixed: false)))
        XCTAssertEqual(try activeNames().last, "Pets")
        XCTAssertEqual(try category(named: "Pets").emoji, "🐶")

        // Empty & duplicate rejected
        XCTAssertEqual(try repo.addCategory(CategoryInput(name: " ", emoji: nil, isFixed: false)), .emptyName)
        XCTAssertEqual(try repo.addCategory(CategoryInput(name: "transport", emoji: nil, isFixed: false)), .duplicateName)

        // Rename, toggle fixed, clear emoji
        let food = try category(named: "Food & drinks")
        XCTAssertNil(try repo.updateCategory(id: food.id, input: CategoryInput(name: "Eating", emoji: "", isFixed: true)))
        let updated = try category(named: "Eating")
        XCTAssertTrue(updated.isFixed)
        XCTAssertNil(updated.emoji)
        XCTAssertEqual(try repo.updateCategory(id: food.id, input: CategoryInput(name: "Health", emoji: nil, isFixed: false)), .duplicateName)

        // Archive keeps expenses linked
        let other = try category(named: "Other")
        let exp = try repo.addExpense(ExpenseInput(amount: 100, categoryId: other.id, date: "2026-10-28", note: nil))
        XCTAssertNil(try repo.archiveCategory(id: other.id))
        XCTAssertFalse(try activeNames().contains("Other"))
        XCTAssertEqual(try repo.getExpense(id: exp.id)?.categoryId, other.id)
        XCTAssertTrue(try category(named: "Other").archived)

        // Restore at end unless duplicate
        let shopping = try category(named: "Shopping")
        XCTAssertNil(try repo.archiveCategory(id: shopping.id))
        XCTAssertNil(try repo.restoreCategory(id: shopping.id))
        XCTAssertEqual(try activeNames().last, "Shopping")

        XCTAssertNil(try repo.archiveCategory(id: shopping.id))
        XCTAssertNil(try repo.addCategory(CategoryInput(name: "Shopping", emoji: nil, isFixed: false)))
        XCTAssertEqual(try repo.restoreCategory(id: shopping.id), .duplicateName)

        // Move skips archived and supports arbitrary offsets
        let entIndex = try activeNames().firstIndex(of: "Entertainment")!
        try repo.moveCategories(fromOffsets: IndexSet(integer: entIndex), toOffset: 1)
        XCTAssertEqual(Array(try activeNames().prefix(3)), ["Eating", "Entertainment", "Transport"])

        // Never archive last active
        let active = try repo.listCategories().filter { !$0.archived }
        for c in active.dropFirst() {
            XCTAssertNil(try repo.archiveCategory(id: c.id))
        }
        XCTAssertEqual(try repo.archiveCategory(id: active[0].id), .lastActive)
    }

    func testMoveCategoriesArbitraryOffsetsAndPreservesArchived() throws {
        // Archive two interleaved categories to verify archived order stays intact.
        let transport = try category(named: "Transport")
        let health = try category(named: "Health")
        let transportOrder = transport.order
        let healthOrder = health.order
        XCTAssertNil(try repo.archiveCategory(id: transport.id))
        XCTAssertNil(try repo.archiveCategory(id: health.id))

        XCTAssertEqual(try activeNames(), [
            "Food & drinks",
            "Shopping",
            "Entertainment",
            "Bills & utilities",
            "Housing",
            "Other",
        ])

        // Move first active item to the end.
        try repo.moveCategories(fromOffsets: IndexSet(integer: 0), toOffset: 6)
        XCTAssertEqual(try activeNames(), [
            "Shopping",
            "Entertainment",
            "Bills & utilities",
            "Housing",
            "Other",
            "Food & drinks",
        ])

        // Move last active item to index 1.
        try repo.moveCategories(fromOffsets: IndexSet(integer: 5), toOffset: 1)
        XCTAssertEqual(try activeNames(), [
            "Shopping",
            "Food & drinks",
            "Entertainment",
            "Bills & utilities",
            "Housing",
            "Other",
        ])

        // No-op moves leave order unchanged.
        try repo.moveCategories(fromOffsets: IndexSet(integer: 2), toOffset: 2)
        try repo.moveCategories(fromOffsets: IndexSet(integer: 2), toOffset: 3)
        XCTAssertEqual(try activeNames(), [
            "Shopping",
            "Food & drinks",
            "Entertainment",
            "Bills & utilities",
            "Housing",
            "Other",
        ])

        // Archived categories keep their original order values untouched.
        XCTAssertEqual(try category(named: "Transport").order, transportOrder)
        XCTAssertEqual(try category(named: "Health").order, healthOrder)

        // Handles duplicate order values from an imported backup gracefully.
        let dupBackup = BackupData(
            expenses: [],
            categories: [
                Pebble.Category(id: "a", name: "Alpha", emoji: nil, isFixed: false, order: 0, archived: false),
                Pebble.Category(id: "b", name: "Beta", emoji: nil, isFixed: false, order: 0, archived: false),
                Pebble.Category(id: "c", name: "Gamma", emoji: nil, isFixed: false, order: 0, archived: false),
                Pebble.Category(id: "d", name: "Archived", emoji: nil, isFixed: false, order: 0, archived: true),
            ],
            noSpendDays: [],
            settings: AppSettings(currency: "USD")
        )
        try repo.replaceAll(dupBackup)
        try repo.moveCategories(fromOffsets: IndexSet(integer: 2), toOffset: 0)
        XCTAssertEqual(try activeNames(), ["Gamma", "Alpha", "Beta"])
        XCTAssertEqual(try repo.listCategories().filter(\.archived).map(\.name), ["Archived"])
    }

    // MARK: - Currency rescaling

    func testSetCurrencyRescalesMinorUnits() throws {
        try repo.setCurrency("USD")
        let catId = try someCategoryId()
        let a = try repo.addExpense(ExpenseInput(amount: 150_000, categoryId: catId, date: "2026-10-28", note: nil))
        let b = try repo.addExpense(ExpenseInput(amount: 1250, categoryId: catId, date: "2026-10-28", note: nil))

        try repo.setCurrency("JPY")
        XCTAssertEqual(try repo.getSettings().currency, "JPY")
        XCTAssertEqual(try repo.getExpense(id: a.id)?.amount, 1500)
        XCTAssertEqual(try repo.getExpense(id: b.id)?.amount, 13)

        try repo.setCurrency("THB")
        XCTAssertEqual(try repo.getExpense(id: a.id)?.amount, 150_000)

        // Matching decimal digits relabels without changing minor units
        try repo.setCurrency("EUR")
        XCTAssertEqual(try repo.getExpense(id: a.id)?.amount, 150_000)
    }

    // MARK: - Backup export / replaceAll

    func testBackupExportAndReplaceAll() throws {
        let catId = try someCategoryId()
        _ = try repo.addExpense(ExpenseInput(amount: 1250, categoryId: catId, date: "2026-10-28", note: "lunch"))
        _ = try repo.addExpense(ExpenseInput(amount: 300, categoryId: catId, date: "2026-10-27", note: nil))
        _ = try repo.markNoSpend(date: "2026-10-26", today: "2026-10-31")
        _ = try repo.addCategory(CategoryInput(name: "Pets", emoji: "🐶", isFixed: false))
        try repo.setCurrency("THB")

        let before = try repo.exportAll()
        let encoded = BackupCodec.serializeBackup(before)
        guard case let .ok(parsedData, _) = BackupCodec.parseBackup(encoded) else {
            return XCTFail("Backup failed to parse")
        }

        // Replace into fresh database
        let freshContainer = try PebbleModelContainer.make(inMemory: true)
        let freshRepo = PebbleRepository(container: freshContainer)
        try freshRepo.seedIfNeeded(localeIdentifier: "en-US")
        try freshRepo.replaceAll(parsedData)

        let after = try freshRepo.exportAll()
        XCTAssertEqual(after.expenses.sorted { $0.id < $1.id }, before.expenses.sorted { $0.id < $1.id })
        XCTAssertEqual(after.categories.sorted { $0.id < $1.id }, before.categories.sorted { $0.id < $1.id })
        XCTAssertEqual(after.noSpendDays, before.noSpendDays)
        XCTAssertEqual(after.settings, AppSettings(currency: "THB"))

        // Replaces with same IDs (re-importing identical backup) also succeeds cleanly
        try freshRepo.replaceAll(parsedData)
        XCTAssertEqual(try freshRepo.exportAll().expenses.count, before.expenses.count)

        // Replaces rather than merges
        try freshRepo.replaceAll(
            BackupData(
                expenses: [],
                categories: [Pebble.Category(id: "only", name: "Only", emoji: nil, isFixed: false, order: 0, archived: false)],
                noSpendDays: [],
                settings: AppSettings(currency: "EUR")
            )
        )
        let replaced = try freshRepo.exportAll()
        XCTAssertTrue(replaced.expenses.isEmpty)
        XCTAssertEqual(replaced.categories.map(\.name), ["Only"])
        XCTAssertEqual(replaced.settings, AppSettings(currency: "EUR"))
    }
}
