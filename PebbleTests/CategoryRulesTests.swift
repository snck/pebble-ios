import XCTest
@testable import Pebble

final class CategoryRulesTests: XCTestCase {
    private func cat(_ id: String, _ name: String, archived: Bool = false, order: Int = 0) -> Pebble.Category {
        Pebble.Category(id: id, name: name, emoji: nil, isFixed: false, order: order, archived: archived)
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
}
