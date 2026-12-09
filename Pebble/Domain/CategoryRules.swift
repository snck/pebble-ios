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

    /// Case-insensitive match on category name or emoji, preserving input order.
    static func filterCategories(_ categories: [Category], query: String) -> [Category] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if q.isEmpty { return categories }
        return categories.filter { category in
            category.name.localizedCaseInsensitiveContains(q)
                || (category.emoji?.contains(q) == true)
        }
    }

    /// Result of packing category chips into a maximum number of rows.
    struct ChipPacking: Equatable, Sendable {
        /// Ordered indices into the input category list to show inline.
        let visibleIndices: [Int]
        /// Whether the "More ›" overflow trigger should be displayed after `visibleIndices`.
        let showMore: Bool
    }

    /// Packs category chips into at most `maxRows` wrapping rows.
    ///
    /// - If all chips fit within `maxRows`, returns all indices with `showMore == false`.
    /// - If they overflow, packs as many leading chips as fit alongside a trailing `moreWidth` chip.
    /// - If `selectedIndex` falls in the overflow portion, surfaces it immediately before the
    ///   "More ›" chip (bumping trailing non-selected chips as needed) so it stays visible
    ///   without disturbing earlier rows.
    static func packCategoryChips(
        widths: [Double],
        moreWidth: Double,
        selectedIndex: Int?,
        maxWidth: Double,
        spacing: Double = 6,
        maxRows: Int = 3
    ) -> ChipPacking {
        guard !widths.isEmpty else {
            return ChipPacking(visibleIndices: [], showMore: false)
        }
        guard maxRows > 0 else {
            return ChipPacking(visibleIndices: [], showMore: true)
        }
        guard maxWidth > 0, maxWidth.isFinite else {
            return ChipPacking(visibleIndices: Array(widths.indices), showMore: false)
        }

        if fitsInRows(widths, maxWidth: maxWidth, spacing: spacing, maxRows: maxRows) {
            return ChipPacking(visibleIndices: Array(widths.indices), showMore: false)
        }

        let clampedMore = min(moreWidth, maxWidth)
        var naturalCount = 0
        var row = 1
        var currentX: Double = 0

        for index in widths.indices {
            let width = min(widths[index], maxWidth)
            if currentX > 0 && currentX + spacing + width > maxWidth {
                row += 1
                if row > maxRows { break }
                currentX = width
            } else {
                currentX = currentX == 0 ? width : currentX + spacing + width
            }

            let moreRow = (currentX > 0 && currentX + spacing + clampedMore > maxWidth) ? row + 1 : row
            if moreRow <= maxRows {
                naturalCount = index + 1
            } else {
                break
            }
        }

        if let sel = selectedIndex, widths.indices.contains(sel), sel >= naturalCount {
            for prefixCount in stride(from: naturalCount, through: 0, by: -1) {
                var candidate = Array(widths[0..<prefixCount])
                candidate.append(widths[sel])
                candidate.append(moreWidth)
                if fitsInRows(candidate, maxWidth: maxWidth, spacing: spacing, maxRows: maxRows) {
                    return ChipPacking(
                        visibleIndices: Array(0..<prefixCount) + [sel],
                        showMore: true
                    )
                }
            }
            return ChipPacking(visibleIndices: [sel], showMore: true)
        }

        return ChipPacking(visibleIndices: Array(0..<naturalCount), showMore: true)
    }

    private static func fitsInRows(
        _ widths: [Double],
        maxWidth: Double,
        spacing: Double,
        maxRows: Int
    ) -> Bool {
        guard !widths.isEmpty else { return true }
        var row = 1
        var currentX: Double = 0
        for rawWidth in widths {
            let width = min(rawWidth, maxWidth)
            if currentX > 0 && currentX + spacing + width > maxWidth {
                row += 1
                if row > maxRows { return false }
                currentX = width
            } else {
                currentX = currentX == 0 ? width : currentX + spacing + width
            }
        }
        return true
    }
}
