import XCTest
@testable import Pebble

final class MoneyTests: XCTestCase {
    func testFractionDigits() {
        XCTAssertEqual(Money.fractionDigits(for: "USD"), 2)
        XCTAssertEqual(Money.fractionDigits(for: "THB"), 2)
        XCTAssertEqual(Money.fractionDigits(for: "JPY"), 0)
    }

    func testParseAmountWholeAndDecimal() {
        XCTAssertEqual(Money.parseAmount("12", currency: "USD"), 1200)
        XCTAssertEqual(Money.parseAmount("12.5", currency: "USD"), 1250)
        XCTAssertEqual(Money.parseAmount("12.50", currency: "USD"), 1250)
        XCTAssertEqual(Money.parseAmount("0.05", currency: "USD"), 5)
        XCTAssertEqual(Money.parseAmount(".5", currency: "USD"), 50)
        XCTAssertEqual(Money.parseAmount("12.", currency: "USD"), 1200)
    }

    func testParseAmountCommaDecimalAndThousands() {
        XCTAssertEqual(Money.parseAmount("12,50", currency: "EUR"), 1250)
        XCTAssertEqual(Money.parseAmount("12,5", currency: "EUR"), 1250)
        XCTAssertEqual(Money.parseAmount("1,000", currency: "USD"), 100_000)
        XCTAssertEqual(Money.parseAmount("1.000", currency: "EUR"), 100_000)
        XCTAssertEqual(Money.parseAmount("1,000.50", currency: "USD"), 100_050)
        XCTAssertEqual(Money.parseAmount("1.000,50", currency: "EUR"), 100_050)
        XCTAssertEqual(Money.parseAmount("1,500", currency: "JPY"), 1500)
    }

    func testParseAmountZeroDecimalAndWhitespaceAndInvalid() {
        XCTAssertEqual(Money.parseAmount("500", currency: "JPY"), 500)
        XCTAssertNil(Money.parseAmount("500.5", currency: "JPY"))
        XCTAssertEqual(Money.parseAmount(" 12.50 ", currency: "USD"), 1250)

        for bad in ["", ".", ",", "0", "0.00", "-5", "abc", "12a", "1.2345", "1e3"] {
            XCTAssertNil(Money.parseAmount(bad, currency: "USD"), "Expected nil for '\(bad)'")
        }
    }

    func testToAmountInputRoundTrips() {
        XCTAssertEqual(Money.toAmountInput(1250, currency: "USD"), "12.50")
        XCTAssertEqual(Money.toAmountInput(5, currency: "USD"), "0.05")
        XCTAssertEqual(Money.toAmountInput(1500, currency: "JPY"), "1500")
        for (minor, cur) in [(Int64(1250), "USD"), (5, "THB"), (100_000, "EUR"), (1500, "JPY")] {
            XCTAssertEqual(Money.parseAmount(Money.toAmountInput(minor, currency: cur), currency: cur), minor)
        }
    }

    func testFormatAmount() {
        let enUS = Locale(identifier: "en_US")
        XCTAssertEqual(Money.formatAmount(1250, currency: "USD", locale: enUS), "$12.50")
        XCTAssertEqual(Money.formatAmount(1500, currency: "JPY", locale: enUS), "¥1,500")
    }

    func testRescaleMinor() {
        XCTAssertEqual(Money.rescaleMinor(150_000, fromDigits: 2, toDigits: 0), 1500)
        XCTAssertEqual(Money.rescaleMinor(1500, fromDigits: 0, toDigits: 2), 150_000)
        XCTAssertEqual(Money.rescaleMinor(1250, fromDigits: 2, toDigits: 2), 1250)
        XCTAssertEqual(Money.rescaleMinor(12_345, fromDigits: 3, toDigits: 2), 1235)

        XCTAssertEqual(Money.rescaleMinor(1250, fromDigits: 2, toDigits: 0), 13)
        XCTAssertEqual(Money.rescaleMinor(1249, fromDigits: 2, toDigits: 0), 12)
        XCTAssertEqual(Money.rescaleMinor(5, fromDigits: 2, toDigits: 0), 1)
    }
}
