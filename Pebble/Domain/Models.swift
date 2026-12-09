import Foundation

/// A single logged expense. Amounts are integers in minor units (e.g. 12.50 -> 1250).
struct Expense: Identifiable, Equatable, Hashable, Sendable {
    let id: String
    var amount: Int64
    var categoryId: String
    /// Local calendar date, YYYY-MM-DD.
    var date: String
    var note: String?
    /// Unix epoch milliseconds (compatible with Pebble PWA backups).
    var createdAt: Int64
    var updatedAt: Int64
}

/// A spending category. Archived rather than deleted so past expenses retain their category.
struct Category: Identifiable, Equatable, Hashable, Sendable {
    let id: String
    var name: String
    var emoji: String?
    /// Fixed costs are excluded from the report by default.
    var isFixed: Bool
    var order: Int
    var archived: Bool
}

/// A local calendar date marked as a no-spend day.
struct NoSpendDay: Equatable, Hashable, Sendable {
    /// YYYY-MM-DD, primary key.
    let date: String
}

/// App-wide settings stored locally on device.
struct AppSettings: Equatable, Sendable {
    /// ISO 4217 currency code.
    var currency: String
}

/// Editable fields of an expense.
struct ExpenseInput: Equatable, Sendable {
    var amount: Int64
    var categoryId: String
    var date: String
    var note: String?
}

/// Editable fields of a category.
struct CategoryInput: Equatable, Sendable {
    var name: String
    var emoji: String?
    var isFixed: Bool
}

/// Seeded categories matching Pebble's starter set.
struct StarterCategory: Sendable {
    let name: String
    let emoji: String
    let isFixed: Bool

    static let all: [StarterCategory] = [
        StarterCategory(name: "Food & drinks", emoji: "🍜", isFixed: false),
        StarterCategory(name: "Transport", emoji: "🚌", isFixed: false),
        StarterCategory(name: "Shopping", emoji: "🛍️", isFixed: false),
        StarterCategory(name: "Entertainment", emoji: "🎬", isFixed: false),
        StarterCategory(name: "Health", emoji: "💊", isFixed: false),
        StarterCategory(name: "Bills & utilities", emoji: "💡", isFixed: true),
        StarterCategory(name: "Housing", emoji: "🏠", isFixed: true),
        StarterCategory(name: "Other", emoji: "📦", isFixed: false),
    ]
}
