import CoreFoundation
import Foundation

/// Backup data snapshot compatible with Pebble PWA v1 JSON backups.
struct BackupData: Equatable, Sendable {
    let expenses: [Expense]
    let categories: [Category]
    let noSpendDays: [NoSpendDay]
    let settings: AppSettings
}

enum ParsedBackup: Equatable, Sendable {
    case ok(data: BackupData, exportedAt: String)
    case failure(String)
}

enum BackupCodec {
    static let version = 1

    static func backupFileName(today: String) -> String {
        "pebble-backup-\(today).json"
    }

    static func serializeBackup(_ data: BackupData, exportedAt: Date = Date()) -> String {
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        iso.timeZone = TimeZone(secondsFromGMT: 0)

        let categoriesJSON: [[String: Any]] = data.categories.map { c in
            var obj: [String: Any] = [
                "id": c.id,
                "name": c.name,
                "isFixed": c.isFixed,
                "order": c.order,
                "archived": c.archived,
            ]
            if let emoji = c.emoji, !emoji.isEmpty {
                obj["emoji"] = emoji
            }
            return obj
        }

        let expensesJSON: [[String: Any]] = data.expenses.map { e in
            var obj: [String: Any] = [
                "id": e.id,
                "amount": e.amount,
                "categoryId": e.categoryId,
                "date": e.date,
                "createdAt": e.createdAt,
                "updatedAt": e.updatedAt,
            ]
            if let note = e.note, !note.isEmpty {
                obj["note"] = note
            }
            return obj
        }

        let noSpendJSON: [[String: Any]] = data.noSpendDays.map { ["date": $0.date] }
        let settingsJSON: [String: Any] = ["currency": data.settings.currency]

        let root: [String: Any] = [
            "app": "pebble",
            "version": version,
            "exportedAt": iso.string(from: exportedAt),
            "data": [
                "expenses": expensesJSON,
                "categories": categoriesJSON,
                "noSpendDays": noSpendJSON,
                "settings": settingsJSON,
            ],
        ]

        guard let encoded = try? JSONSerialization.data(
            withJSONObject: root,
            options: [.prettyPrinted, .sortedKeys]
        ),
              let text = String(data: encoded, encoding: .utf8)
        else {
            preconditionFailure("Failed to serialize Pebble backup JSON")
        }
        return text
    }

    /// Validates an entire backup file before anything is written to storage.
    static func parseBackup(_ text: String) -> ParsedBackup {
        guard let rawData = text.data(using: .utf8),
              let jsonObj = try? JSONSerialization.jsonObject(with: rawData, options: [])
        else {
            return .failure("This file isn't a Pebble backup.")
        }

        guard let root = jsonObj as? [String: Any],
              (root["app"] as? String) == "pebble",
              let payload = root["data"] as? [String: Any]
        else {
            return .failure("This file isn't a Pebble backup.")
        }

        guard let versionNum = parseFiniteNumber(root["version"]), versionNum <= Double(version) else {
            return .failure("This backup was made by a newer version of Pebble. Update the app and try again.")
        }

        do {
            let rawCategories = try requireArray(payload, key: "categories")
            let rawExpenses = try requireArray(payload, key: "expenses")
            let rawNoSpend = try requireArray(payload, key: "noSpendDays")
            guard let rawSettings = payload["settings"] as? [String: Any] else {
                throw InvalidBackup("settings")
            }

            let categories = try rawCategories.enumerated().map { try parseCategory($0.element, index: $0.offset) }
            let expenses = try rawExpenses.enumerated().map { try parseExpense($0.element, index: $0.offset) }
            let allNoSpend = try rawNoSpend.enumerated().map { try parseNoSpendDay($0.element, index: $0.offset) }

            let currency = try requireField(rawSettings, key: "currency", wherePath: "settings") { value -> String? in
                guard let s = value as? String, Currencies.isValidCurrencyCode(s) else { return nil }
                return s
            }
            let settings = AppSettings(currency: currency)

            try assertUnique(categories.map(\.id), what: "category ids")
            try assertUnique(expenses.map(\.id), what: "expense ids")
            if !categories.contains(where: { !$0.archived }) {
                throw InvalidBackup("no active categories")
            }

            let categoryIds = Set(categories.map(\.id))
            for (idx, expense) in expenses.enumerated() where !categoryIds.contains(expense.categoryId) {
                throw InvalidBackup("expense \(idx + 1): unknown category")
            }

            // Apply the app's rule rather than reject: a day with expenses isn't a no-spend day.
            let expenseDates = Set(expenses.map(\.date))
            var seenNoSpend = Set<String>()
            var noSpendDays: [NoSpendDay] = []
            for day in allNoSpend {
                if !expenseDates.contains(day.date), seenNoSpend.insert(day.date).inserted {
                    noSpendDays.append(day)
                }
            }

            let exportedAt = root["exportedAt"] as? String ?? ""
            return .ok(
                data: BackupData(
                    expenses: expenses,
                    categories: categories,
                    noSpendDays: noSpendDays,
                    settings: settings
                ),
                exportedAt: exportedAt
            )
        } catch let invalid as InvalidBackup {
            return .failure("This backup looks damaged (\(invalid.path)), so nothing was imported.")
        } catch {
            return .failure("This file isn't a Pebble backup.")
        }
    }

    // MARK: - Validation helpers

    private struct InvalidBackup: Error {
        let path: String
        init(_ path: String) { self.path = path }
    }

    private static func isBool(_ value: Any) -> Bool {
        guard let num = value as? NSNumber else { return false }
        return CFGetTypeID(num) == CFBooleanGetTypeID()
    }

    private static func parseBool(_ value: Any?) -> Bool? {
        guard let value, isBool(value), let boolValue = value as? Bool else { return nil }
        return boolValue
    }

    private static func parseFiniteNumber(_ value: Any?) -> Double? {
        guard let value, !isBool(value), let num = value as? NSNumber else { return nil }
        let d = num.doubleValue
        return d.isFinite ? d : nil
    }

    private static func parsePositiveSafeInt(_ value: Any?) -> Int64? {
        guard let value, !isBool(value), let num = value as? NSNumber else { return nil }
        let d = num.doubleValue
        guard d.isFinite, d > 0, d <= Double(Money.maxSafeMinor), floor(d) == d else { return nil }
        let i = num.int64Value
        guard Double(i) == d, i > 0 else { return nil }
        return i
    }

    private static func parseFiniteInt(_ value: Any?) -> Int? {
        guard let d = parseFiniteNumber(value), floor(d) == d,
              d >= Double(Int.min), d <= Double(Int.max)
        else { return nil }
        return Int(d)
    }

    private static func parseFiniteTimestamp(_ value: Any?) -> Int64? {
        guard let d = parseFiniteNumber(value),
              d >= Double(Int64.min / 2), d <= Double(Int64.max / 2)
        else { return nil }
        return Int64(d.rounded())
    }

    private static func parseNonEmptyString(_ value: Any?) -> String? {
        guard let s = value as? String, !s.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return nil
        }
        return s
    }

    private static func parseOptionalString(_ value: Any?) -> (valid: Bool, value: String?) {
        guard let value else { return (true, nil) }
        if value is NSNull { return (false, nil) }
        guard let s = value as? String else { return (false, nil) }
        return (true, s)
    }

    private static func requireArray(_ obj: [String: Any], key: String) throws -> [Any] {
        guard let arr = obj[key] as? [Any] else { throw InvalidBackup(key) }
        return arr
    }

    private static func requireField<T>(
        _ obj: [String: Any],
        key: String,
        wherePath: String,
        parse: (Any?) -> T?
    ) throws -> T {
        guard let parsed = parse(obj[key]) else {
            throw InvalidBackup("\(wherePath): \(key)")
        }
        return parsed
    }

    private static func parseCategory(_ value: Any, index: Int) throws -> Category {
        let wherePath = "category \(index + 1)"
        guard let obj = value as? [String: Any] else { throw InvalidBackup(wherePath) }

        let id = try requireField(obj, key: "id", wherePath: wherePath, parse: parseNonEmptyString)
        let name = try requireField(obj, key: "name", wherePath: wherePath, parse: parseNonEmptyString)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let isFixed = try requireField(obj, key: "isFixed", wherePath: wherePath, parse: parseBool)
        let order = try requireField(obj, key: "order", wherePath: wherePath, parse: parseFiniteInt)
        let archived = try requireField(obj, key: "archived", wherePath: wherePath, parse: parseBool)

        let emojiParsed = parseOptionalString(obj["emoji"])
        guard emojiParsed.valid else { throw InvalidBackup("\(wherePath): emoji") }
        let emoji = (emojiParsed.value?.isEmpty == false) ? emojiParsed.value : nil

        return Category(
            id: id,
            name: name,
            emoji: emoji,
            isFixed: isFixed,
            order: order,
            archived: archived
        )
    }

    private static func parseExpense(_ value: Any, index: Int) throws -> Expense {
        let wherePath = "expense \(index + 1)"
        guard let obj = value as? [String: Any] else { throw InvalidBackup(wherePath) }

        let id = try requireField(obj, key: "id", wherePath: wherePath, parse: parseNonEmptyString)
        let amount = try requireField(obj, key: "amount", wherePath: wherePath, parse: parsePositiveSafeInt)
        let categoryId = try requireField(obj, key: "categoryId", wherePath: wherePath, parse: parseNonEmptyString)
        let date = try requireField(obj, key: "date", wherePath: wherePath) { v -> String? in
            guard let s = v as? String, PebbleDate.isValidISODate(s) else { return nil }
            return s
        }
        let createdAt = try requireField(obj, key: "createdAt", wherePath: wherePath, parse: parseFiniteTimestamp)
        let updatedAt = try requireField(obj, key: "updatedAt", wherePath: wherePath, parse: parseFiniteTimestamp)

        let noteParsed = parseOptionalString(obj["note"])
        guard noteParsed.valid else { throw InvalidBackup("\(wherePath): note") }
        let trimmedNote = noteParsed.value?.trimmingCharacters(in: .whitespacesAndNewlines)
        let note = (trimmedNote?.isEmpty == false) ? trimmedNote : nil

        return Expense(
            id: id,
            amount: amount,
            categoryId: categoryId,
            date: date,
            note: note,
            createdAt: createdAt,
            updatedAt: updatedAt
        )
    }

    private static func parseNoSpendDay(_ value: Any, index: Int) throws -> NoSpendDay {
        let wherePath = "no-spend day \(index + 1)"
        guard let obj = value as? [String: Any] else { throw InvalidBackup(wherePath) }
        let date = try requireField(obj, key: "date", wherePath: wherePath) { v -> String? in
            guard let s = v as? String, PebbleDate.isValidISODate(s) else { return nil }
            return s
        }
        return NoSpendDay(date: date)
    }

    private static func assertUnique(_ values: [String], what: String) throws {
        if Set(values).count != values.count {
            throw InvalidBackup("duplicate \(what)")
        }
    }
}
