import XCTest
@testable import Pebble

final class CategoryRulesTests: XCTestCase {
    private func cat(
        _ id: String,
        _ name: String,
        emoji: String? = nil,
        archived: Bool = false,
        order: Int = 0
    ) -> Pebble.Category {
        Pebble.Category(id: id, name: name, emoji: emoji, isFixed: false, order: order, archived: archived)
    }

    func testNormalizeCategoryName() {
        XCTAssertEqual(CategoryRules.normalizeCategoryName("  Eating   out "), "Eating out")
    }

    func testLastGraphemeEmojiAware() {
        XCTAssertEqual(CategoryRules.lastGrapheme("🍜"), "🍜")
        XCTAssertEqual(CategoryRules.lastGrapheme("🍜🚌"), "🚌")
        XCTAssertEqual(CategoryRules.lastGrapheme("👩‍👩‍👧"), "👩‍👩‍👧")
        XCTAssertEqual(CategoryRules.lastGrapheme("🏳️‍🌈"), "🏳️‍🌈")
        XCTAssertEqual(CategoryRules.lastGrapheme("👍🏽"), "👍🏽")
        XCTAssertEqual(CategoryRules.lastGrapheme("ab"), "b")
        XCTAssertEqual(CategoryRules.lastGrapheme("  "), "")
    }

    func testValidateCategoryName() {
        let categories = [cat("a", "Food"), cat("b", "Old", archived: true)]
        XCTAssertEqual(CategoryRules.validateCategoryName("", categories: categories), .emptyName)
        XCTAssertEqual(CategoryRules.validateCategoryName("food", categories: categories), .duplicateName)
        XCTAssertNil(CategoryRules.validateCategoryName("Food", categories: categories, exceptId: "a"))
        XCTAssertNil(CategoryRules.validateCategoryName("Old", categories: categories))
    }

    func testNextOrder() {
        XCTAssertEqual(CategoryRules.nextOrder([cat("a", "A", order: 3), cat("b", "B", archived: true, order: 7)]), 8)
        XCTAssertEqual(CategoryRules.nextOrder([]), 0)
    }

    func testEmojiCatalogIntegrity() {
        let all = CategoryEmojiCatalog.allEmojis
        XCTAssertFalse(all.isEmpty)
        XCTAssertEqual(Set(all).count, all.count, "Catalog should not contain duplicate emojis")
        for emoji in all {
            XCTAssertEqual(CategoryRules.lastGrapheme(emoji), emoji, "Expected single grapheme: \(emoji)")
        }
        for starter in StarterCategory.all {
            XCTAssertTrue(all.contains(starter.emoji), "Missing starter emoji \(starter.emoji)")
        }
    }

    func testFilterCategories() {
        let categories = [
            cat("1", "Food & drinks", emoji: "🍜", order: 0),
            cat("2", "Transport", emoji: "🚌", order: 1),
            cat("3", "Coffee & snacks", emoji: "☕️", order: 2),
            cat("4", "Health", emoji: "💊", order: 3),
        ]

        XCTAssertEqual(CategoryRules.filterCategories(categories, query: ""), categories)
        XCTAssertEqual(CategoryRules.filterCategories(categories, query: "   "), categories)
        XCTAssertEqual(
            CategoryRules.filterCategories(categories, query: "food").map(\.id),
            ["1"]
        )
        XCTAssertEqual(
            CategoryRules.filterCategories(categories, query: "  &  ").map(\.id),
            ["1", "3"]
        )
        XCTAssertEqual(
            CategoryRules.filterCategories(categories, query: "☕️").map(\.id),
            ["3"]
        )
        XCTAssertEqual(CategoryRules.filterCategories(categories, query: "travel"), [])
    }

    func testPackCategoryChipsFitsWithoutOverflow() {
        // 3 rows of 2 chips each: 100 + 6 + 100 = 206 <= 206
        let result = CategoryRules.packCategoryChips(
            widths: [100, 100, 100, 100, 100, 100],
            moreWidth: 70,
            selectedIndex: nil,
            maxWidth: 206,
            spacing: 6,
            maxRows: 3
        )
        XCTAssertEqual(result, CategoryRules.ChipPacking(visibleIndices: [0, 1, 2, 3, 4, 5], showMore: false))
    }

    func testPackCategoryChipsOverflowsAndReservesMore() {
        // Row 1: 100, 100 (206)
        // Row 2: 100, 100 (206)
        // Row 3: 100 + More(70) = 176 <= 206 (adding chip 5 would push More to row 4)
        let result = CategoryRules.packCategoryChips(
            widths: [100, 100, 100, 100, 100, 100, 100],
            moreWidth: 70,
            selectedIndex: nil,
            maxWidth: 206,
            spacing: 6,
            maxRows: 3
        )
        XCTAssertEqual(result, CategoryRules.ChipPacking(visibleIndices: [0, 1, 2, 3, 4], showMore: true))
    }

    func testPackCategoryChipsKeepsPositionWhenVisibleChipSelected() {
        let result = CategoryRules.packCategoryChips(
            widths: [100, 100, 100, 100, 100, 100, 100],
            moreWidth: 70,
            selectedIndex: 2,
            maxWidth: 206,
            spacing: 6,
            maxRows: 3
        )
        XCTAssertEqual(result, CategoryRules.ChipPacking(visibleIndices: [0, 1, 2, 3, 4], showMore: true))
    }

    func testPackCategoryChipsSurfacesSelectedOverflowBeforeMore() {
        // Natural prefix is [0, 1, 2, 3, 4]. Selecting index 6 (width 100) bumps index 4 so
        // Row 1: 0, 1; Row 2: 2, 3; Row 3: 6, More.
        let result = CategoryRules.packCategoryChips(
            widths: [100, 100, 100, 100, 100, 100, 100],
            moreWidth: 70,
            selectedIndex: 6,
            maxWidth: 206,
            spacing: 6,
            maxRows: 3
        )
        XCTAssertEqual(result, CategoryRules.ChipPacking(visibleIndices: [0, 1, 2, 3, 6], showMore: true))
    }

    func testPackCategoryChipsSurfacesSmallSelectedChipWithoutUnnecessaryBump() {
        // Row 1: 0(100), 1(100)
        // Row 2: 2(100), 3(100)
        // Row 3: 4(60) + More(70) = 136 (index 5 width 100 doesn't fit, so naturalCount = 5)
        // Selecting index 6 (width 40): 60 + 6 + 40 + 6 + 70 = 182 <= 206 -> keeps index 4!
        let result = CategoryRules.packCategoryChips(
            widths: [100, 100, 100, 100, 60, 100, 40],
            moreWidth: 70,
            selectedIndex: 6,
            maxWidth: 206,
            spacing: 6,
            maxRows: 3
        )
        XCTAssertEqual(result, CategoryRules.ChipPacking(visibleIndices: [0, 1, 2, 3, 4, 6], showMore: true))
    }

    func testPackCategoryChipsClampsUltraWideChips() {
        // 4 ultra-wide chips (each clamped to 300) cannot fit in 3 rows.
        // Row 1: 0(300), Row 2: 1(300), Row 3: More(70) -> naturalCount = 2.
        let natural = CategoryRules.packCategoryChips(
            widths: [400, 400, 400, 400],
            moreWidth: 70,
            selectedIndex: nil,
            maxWidth: 300,
            spacing: 6,
            maxRows: 3
        )
        XCTAssertEqual(natural, CategoryRules.ChipPacking(visibleIndices: [0, 1], showMore: true))

        // Selecting index 3 bumps index 1: Row 1: 0, Row 2: 3, Row 3: More.
        let selected = CategoryRules.packCategoryChips(
            widths: [400, 400, 400, 400],
            moreWidth: 70,
            selectedIndex: 3,
            maxWidth: 300,
            spacing: 6,
            maxRows: 3
        )
        XCTAssertEqual(selected, CategoryRules.ChipPacking(visibleIndices: [0, 3], showMore: true))
    }

    func testPackCategoryChipsEdgeCases() {
        XCTAssertEqual(
            CategoryRules.packCategoryChips(widths: [], moreWidth: 70, selectedIndex: nil, maxWidth: 300),
            CategoryRules.ChipPacking(visibleIndices: [], showMore: false)
        )
        // Unmeasured width falls back to showing all without overflow
        XCTAssertEqual(
            CategoryRules.packCategoryChips(widths: [100, 100], moreWidth: 70, selectedIndex: nil, maxWidth: 0),
            CategoryRules.ChipPacking(visibleIndices: [0, 1], showMore: false)
        )
        // Infinite width fits everything on one row
        XCTAssertEqual(
            CategoryRules.packCategoryChips(widths: [100, 100, 100, 100], moreWidth: 70, selectedIndex: nil, maxWidth: .infinity),
            CategoryRules.ChipPacking(visibleIndices: [0, 1, 2, 3], showMore: false)
        )
    }
}
