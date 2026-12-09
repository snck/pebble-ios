import Foundation
import SwiftData

@Model
final class ExpenseRecord {
    @Attribute(.unique) var id: String
    var amount: Int64
    var categoryId: String
    var date: String
    var note: String?
    var createdAt: Int64
    var updatedAt: Int64

    init(
        id: String,
        amount: Int64,
        categoryId: String,
        date: String,
        note: String?,
        createdAt: Int64,
        updatedAt: Int64
    ) {
        self.id = id
        self.amount = amount
        self.categoryId = categoryId
        self.date = date
        self.note = note
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    func toDomain() -> Expense {
        Expense(
            id: id,
            amount: amount,
            categoryId: categoryId,
            date: date,
            note: note,
            createdAt: createdAt,
            updatedAt: updatedAt
        )
    }
}

@Model
final class CategoryRecord {
    @Attribute(.unique) var id: String
    var name: String
    var emoji: String?
    var isFixed: Bool
    var order: Int
    var archived: Bool

    init(
        id: String,
        name: String,
        emoji: String?,
        isFixed: Bool,
        order: Int,
        archived: Bool
    ) {
        self.id = id
        self.name = name
        self.emoji = emoji
        self.isFixed = isFixed
        self.order = order
        self.archived = archived
    }

    func toDomain() -> Category {
        Category(
            id: id,
            name: name,
            emoji: emoji,
            isFixed: isFixed,
            order: order,
            archived: archived
        )
    }
}

@Model
final class NoSpendDayRecord {
    @Attribute(.unique) var date: String

    init(date: String) {
        self.date = date
    }

    func toDomain() -> NoSpendDay {
        NoSpendDay(date: date)
    }
}

@Model
final class SettingsRecord {
    @Attribute(.unique) var key: String
    var currency: String

    init(key: String = "app", currency: String) {
        self.key = key
        self.currency = currency
    }
}

enum PebbleModelContainer {
    static let schema = Schema([
        ExpenseRecord.self,
        CategoryRecord.self,
        NoSpendDayRecord.self,
        SettingsRecord.self,
    ])

    static func make(inMemory: Bool = false) throws -> ModelContainer {
        if !inMemory,
           let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first {
            try? FileManager.default.createDirectory(at: appSupport, withIntermediateDirectories: true)
        }
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: inMemory)
        return try ModelContainer(for: schema, configurations: [config])
    }
}
