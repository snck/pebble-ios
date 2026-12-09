import XCTest
@testable import Pebble

final class ReportEngineTests: XCTestCase {
    private var seq: Int64 = 0

    private let categories: [String: Pebble.Category] = {
        let list = [
            Pebble.Category(id: "food", name: "food", emoji: nil, isFixed: false, order: 0, archived: false),
            Pebble.Category(id: "transport", name: "transport", emoji: nil, isFixed: false, order: 1, archived: false),
            Pebble.Category(id: "fun", name: "fun", emoji: nil, isFixed: false, order: 2, archived: false),
            Pebble.Category(id: "rent", name: "rent", emoji: nil, isFixed: true, order: 3, archived: false),
            Pebble.Category(id: "old", name: "old", emoji: nil, isFixed: false, order: 4, archived: true),
        ]
        return Dictionary(uniqueKeysWithValues: list.map { ($0.id, $0) })
    }()

    private func exp(_ categoryId: String, _ amount: Int64) -> Expense {
        seq += 1
        return Expense(
            id: "e\(seq)",
            amount: amount,
            categoryId: categoryId,
            date: "2026-10-15",
            note: nil,
            createdAt: seq,
            updatedAt: seq
        )
    }

    func testLargestRemainderAlwaysSumsTo100() {
        let cases: [[Int64]] = [[1, 1, 1], [1, 2, 3, 4, 5, 6, 7], [999, 1], [33, 33, 34], [1, 1, 1, 1, 1, 1]]
        for values in cases {
            XCTAssertEqual(ReportEngine.largestRemainder(values).reduce(0, +), 100)
        }
        XCTAssertEqual(ReportEngine.largestRemainder([1, 1, 1]), [34, 33, 33])
        XCTAssertEqual(ReportEngine.largestRemainder([2, 1]), [67, 33])
        XCTAssertEqual(ReportEngine.largestRemainder([]), [])
        XCTAssertEqual(ReportEngine.largestRemainder([0, 0]), [0, 0])
    }

    func testComputeReportOrderingTiesFixedAndTinyShare() {
        let r = ReportEngine.computeReport(
            expenses: [exp("food", 300), exp("transport", 600), exp("food", 300), exp("fun", 100)],
            categoriesById: categories,
            includeFixed: false
        )
        XCTAssertEqual(r.rows.map(\.category.id), ["food", "transport", "fun"])
        XCTAssertEqual(r.rows.map(\.percent), [46, 46, 8])
        XCTAssertEqual(r.rows.map(\.percent).reduce(0, +), 100)
        XCTAssertEqual(r.expenseCount, 4)

        // Tie breaking by category order.
        let tied = ReportEngine.computeReport(
            expenses: [exp("fun", 100), exp("food", 100)],
            categoriesById: categories,
            includeFixed: false
        )
        XCTAssertEqual(tied.rows.map(\.category.id), ["food", "fun"])

        // Excludes fixed by default.
        let fixedHidden = ReportEngine.computeReport(
            expenses: [exp("food", 100), exp("rent", 10_000), exp("rent", 500)],
            categoriesById: categories,
            includeFixed: false
        )
        XCTAssertEqual(fixedHidden.rows.map(\.category.id), ["food"])
        XCTAssertEqual(fixedHidden.rows.first?.percent, 100)
        XCTAssertEqual(fixedHidden.expenseCount, 1)
        XCTAssertEqual(fixedHidden.hiddenFixedCount, 2)

        // Includes fixed when asked.
        let fixedShown = ReportEngine.computeReport(
            expenses: [exp("food", 100), exp("rent", 300)],
            categoriesById: categories,
            includeFixed: true
        )
        XCTAssertEqual(fixedShown.rows.map(\.category.id), ["rent", "food"])
        XCTAssertEqual(fixedShown.rows.map(\.percent), [75, 25])
        XCTAssertEqual(fixedShown.expenseCount, 2)
        XCTAssertEqual(fixedShown.hiddenFixedCount, 0)

        // Tiny share -> "<1%".
        let tiny = ReportEngine.computeReport(
            expenses: [exp("food", 100_000), exp("fun", 100)],
            categoriesById: categories,
            includeFixed: false
        )
        XCTAssertEqual(tiny.rows.map(\.label), ["100%", "<1%"])
        XCTAssertGreaterThan(tiny.rows[1].fraction, 0)

        // Exact fractions.
        let exact = ReportEngine.computeReport(
            expenses: [exp("food", 200), exp("fun", 100)],
            categoriesById: categories,
            includeFixed: false
        )
        XCTAssertEqual(exact.rows[0].fraction, 2.0 / 3.0, accuracy: 1e-12)
        XCTAssertEqual(exact.rows[1].fraction, 1.0 / 3.0, accuracy: 1e-12)

        // Archived kept.
        let archived = ReportEngine.computeReport(expenses: [exp("old", 100)], categoriesById: categories, includeFixed: false)
        XCTAssertEqual(archived.rows.first?.category.name, "old")

        // Empty month and fixed-only month.
        XCTAssertEqual(
            ReportEngine.computeReport(expenses: [], categoriesById: categories, includeFixed: false),
            Report(rows: [], expenseCount: 0, hiddenFixedCount: 0)
        )
        let onlyFixed = ReportEngine.computeReport(expenses: [exp("rent", 1000)], categoriesById: categories, includeFixed: false)
        XCTAssertTrue(onlyFixed.rows.isEmpty)
        XCTAssertEqual(onlyFixed.hiddenFixedCount, 1)
    }

    func testCompareShares() {
        func makeReport(_ pairs: [(String, Int64)], includeFixed: Bool = false) -> Report {
            ReportEngine.computeReport(
                expenses: pairs.map { exp($0.0, $0.1) },
                categoriesById: categories,
                includeFixed: includeFixed
            )
        }

        let prev = makeReport([("food", 32), ("transport", 50), ("fun", 18)])
        let curr = makeReport([("food", 45), ("transport", 37), ("fun", 18)])
        XCTAssertEqual(
            ReportEngine.compareShares(current: curr, previous: prev),
            ["food": "up from 32%", "transport": "down from 50%", "fun": "same as last month"]
        )

        let newCat = ReportEngine.compareShares(
            current: makeReport([("food", 1), ("old", 1)]),
            previous: makeReport([("food", 1)])
        )
        XCTAssertEqual(newCat["old"], "new this month")

        let tinyPrev = makeReport([("food", 100_000), ("fun", 100)])
        let tinyCurr = makeReport([("food", 90), ("fun", 10)])
        XCTAssertEqual(ReportEngine.compareShares(current: tinyCurr, previous: tinyPrev)["fun"], "up from <1%")

        XCTAssertTrue(ReportEngine.compareShares(current: makeReport([("food", 1)]), previous: makeReport([])).isEmpty)
        XCTAssertTrue(ReportEngine.compareShares(current: makeReport([("food", 1)]), previous: makeReport([("rent", 1)])).isEmpty)
    }

    func testComputeTotalsRespectsIncludeFixedAndAggregatesCategories() {
        let expenses = [
            exp("food", 300),
            exp("transport", 600),
            exp("food", 450),
            exp("rent", 10_000),
            exp("old", 250),
        ]

        let variableOnly = ReportEngine.computeTotals(
            expenses: expenses,
            categoriesById: categories,
            includeFixed: false
        )
        XCTAssertEqual(variableOnly.totalAmount, 1600)
        XCTAssertEqual(variableOnly.byCategoryId, ["food": 750, "transport": 600, "old": 250])

        let withFixed = ReportEngine.computeTotals(
            expenses: expenses,
            categoriesById: categories,
            includeFixed: true
        )
        XCTAssertEqual(withFixed.totalAmount, 11_600)
        XCTAssertEqual(withFixed.byCategoryId, ["food": 750, "transport": 600, "rent": 10_000, "old": 250])

        let empty = ReportEngine.computeTotals(expenses: [], categoriesById: categories, includeFixed: false)
        XCTAssertEqual(empty, ReportTotals(totalAmount: 0, byCategoryId: [:]))

        let onlyFixed = ReportEngine.computeTotals(expenses: [exp("rent", 5000)], categoriesById: categories, includeFixed: false)
        XCTAssertEqual(onlyFixed, ReportTotals(totalAmount: 0, byCategoryId: [:]))
    }
}
