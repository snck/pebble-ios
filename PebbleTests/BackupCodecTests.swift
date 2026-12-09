import XCTest
@testable import Pebble

final class BackupCodecTests: XCTestCase {
    private func sample() -> BackupData {
        BackupData(
            expenses: [
                Expense(id: "e1", amount: 1250, categoryId: "c1", date: "2026-10-30", note: "lunch", createdAt: 1, updatedAt: 2),
                Expense(id: "e2", amount: 90_000, categoryId: "c2", date: "2026-10-01", note: nil, createdAt: 3, updatedAt: 3),
            ],
            categories: [
                Pebble.Category(id: "c1", name: "Food", emoji: "🍜", isFixed: false, order: 0, archived: false),
                Pebble.Category(id: "c2", name: "Rent", emoji: nil, isFixed: true, order: 1, archived: true),
            ],
            noSpendDays: [NoSpendDay(date: "2026-10-29")],
            settings: AppSettings(currency: "THB")
        )
    }

    private func withMutatedData(_ mutate: (inout [String: Any]) -> Void) -> String {
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime]
        let date = iso.date(from: "2026-10-31T12:00:00Z")!
        let text = BackupCodec.serializeBackup(sample(), exportedAt: date)
        var root = try! JSONSerialization.jsonObject(with: Data(text.utf8)) as! [String: Any]
        var data = root["data"] as! [String: Any]
        mutate(&data)
        root["data"] = data
        let out = try! JSONSerialization.data(withJSONObject: root)
        return String(decoding: out, as: UTF8.self)
    }

    private func errorOf(_ text: String) -> String? {
        switch BackupCodec.parseBackup(text) {
        case .ok: return nil
        case let .failure(msg): return msg
        }
    }

    func testRoundTripAndFilename() {
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime]
        let date = iso.date(from: "2026-10-31T12:00:00Z")!
        let parsed = BackupCodec.parseBackup(BackupCodec.serializeBackup(sample(), exportedAt: date))
        XCTAssertEqual(parsed, .ok(data: sample(), exportedAt: "2026-10-31T12:00:00.000Z"))
        XCTAssertEqual(BackupCodec.backupFileName(today: "2026-10-31"), "pebble-backup-2026-10-31.json")
    }

    func testRejectsNonPebbleAndNewerVersion() {
        XCTAssertTrue(errorOf("not json")?.contains("isn't a Pebble backup") == true)
        XCTAssertTrue(errorOf(#"{"app":"other","version":1,"data":{}}"#)?.contains("isn't a Pebble backup") == true)
        XCTAssertTrue(errorOf("[]")?.contains("isn't a Pebble backup") == true)
        XCTAssertTrue(errorOf(#"{"app":"pebble","version":2,"data":{}}"#)?.contains("newer version") == true)
    }

    func testRejectsDamagedFieldsWithExactPath() {
        let cases: [(String, (inout [String: Any]) -> Void)] = [
            ("expense 1: amount", { d in
                var exps = d["expenses"] as! [[String: Any]]
                exps[0]["amount"] = 0
                d["expenses"] = exps
            }),
            ("expense 1: amount", { d in
                var exps = d["expenses"] as! [[String: Any]]
                exps[0]["amount"] = 12.5
                d["expenses"] = exps
            }),
            ("expense 2: date", { d in
                var exps = d["expenses"] as! [[String: Any]]
                exps[1]["date"] = "2026-02-30"
                d["expenses"] = exps
            }),
            ("expense 1: unknown category", { d in
                var exps = d["expenses"] as! [[String: Any]]
                exps[0]["categoryId"] = "nope"
                d["expenses"] = exps
            }),
            ("duplicate expense ids", { d in
                var exps = d["expenses"] as! [[String: Any]]
                exps[1]["id"] = "e1"
                d["expenses"] = exps
            }),
            ("category 1: name", { d in
                var cats = d["categories"] as! [[String: Any]]
                cats[0]["name"] = "  "
                d["categories"] = cats
            }),
            ("no active categories", { d in
                var cats = d["categories"] as! [[String: Any]]
                cats[0]["archived"] = true
                d["categories"] = cats
            }),
            ("no-spend day 1: date", { d in
                var days = d["noSpendDays"] as! [[String: Any]]
                days[0]["date"] = "yesterday"
                d["noSpendDays"] = days
            }),
            ("settings: currency", { d in
                var settings = d["settings"] as! [String: Any]
                settings["currency"] = "XYZW"
                d["settings"] = settings
            }),
            ("expenses", { d in
                d.removeValue(forKey: "expenses")
            }),
        ]

        for (wherePath, mutate) in cases {
            XCTAssertEqual(
                errorOf(withMutatedData(mutate)),
                "This backup looks damaged (\(wherePath)), so nothing was imported.",
                "Case: \(wherePath)"
            )
        }
    }

    func testCleansUpEmptyNotesExtraFieldsAndCollidingNoSpend() {
        let cleaned = BackupCodec.parseBackup(withMutatedData { d in
            var exps = d["expenses"] as! [[String: Any]]
            exps[0]["note"] = "  "
            exps[0]["extra"] = "x"
            d["expenses"] = exps
            var cats = d["categories"] as! [[String: Any]]
            cats[0]["color"] = "red"
            d["categories"] = cats
            d["noSpendDays"] = [
                ["date": "2026-10-30"], // has an expense
                ["date": "2026-10-29"],
                ["date": "2026-10-29"], // duplicate
            ]
        })

        guard case let .ok(data, _) = cleaned else {
            return XCTFail("Expected ok backup")
        }
        XCTAssertNil(data.expenses[0].note)
        XCTAssertEqual(data.noSpendDays, [NoSpendDay(date: "2026-10-29")])
    }
}
