import Foundation

enum CategoryError: Error, Equatable, Sendable {
    case emptyName
    case duplicateName
    case lastActive

    var message: String {
        switch self {
        case .emptyName:
            return "Give the category a name."
        case .duplicateName:
            return "Another category already has this name."
        case .lastActive:
            return "Keep at least one category, so there is somewhere to log expenses."
        }
    }
}

enum CategoryRules {
    static let maxCategoryName = 40

    /// Trims leading/trailing whitespace and collapses internal whitespace runs.
    static func normalizeCategoryName(_ name: String) -> String {
        name
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")
    }

    /// The last character the user typed (extended grapheme cluster / emoji-aware),
    /// so typing a new emoji into the field replaces the old one.
    static func lastGrapheme(_ text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let last = trimmed.last else { return "" }
        return String(last)
    }

    /// Checks a (normalized) name against active categories other than `exceptId`.
    static func validateCategoryName(
        _ name: String,
        categories: [Category],
        exceptId: String? = nil
    ) -> CategoryError? {
        if name.isEmpty { return .emptyName }
        let key = name.lowercased()
        let taken = categories.contains { category in
            !category.archived && category.id != exceptId && category.name.lowercased() == key
        }
        return taken ? .duplicateName : nil
    }

    /// Order value that puts a category after all others (including archived).
    static func nextOrder(_ categories: [Category]) -> Int {
        (categories.map(\.order).max() ?? -1) + 1
    }
}
