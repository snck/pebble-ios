import XCTest
@testable import Pebble

final class CurrenciesTests: XCTestCase {
    func testDefaultCurrencyMapsRegionsAndFallsBack() {
        XCTAssertEqual(Currencies.defaultCurrency(localeIdentifier: "th-TH"), "THB")
        XCTAssertEqual(Currencies.defaultCurrency(localeIdentifier: "en-GB"), "GBP")
        XCTAssertEqual(Currencies.defaultCurrency(localeIdentifier: "de-DE"), "EUR")
        XCTAssertEqual(Currencies.defaultCurrency(localeIdentifier: "ja"), "JPY")
        XCTAssertEqual(Currencies.defaultCurrency(localeIdentifier: "en"), "USD")
        XCTAssertEqual(Currencies.defaultCurrency(localeIdentifier: "xx-AQ"), "USD")
        XCTAssertEqual(Currencies.defaultCurrency(localeIdentifier: "not a locale"), "USD")
    }

    func testListAndFilterCurrencies() {
        let all = Currencies.listCurrencies(locale: Locale(identifier: "en"))
        XCTAssertEqual(all.first(where: { $0.code == "THB" })?.name, "Thai Baht")
        XCTAssertEqual(all.first(where: { $0.code == "USD" })?.name, "US Dollar")
        XCTAssertGreaterThan(all.count, 100)

        let thbMatches = Currencies.filterCurrencies(all, query: "thb").map(\.code)
        XCTAssertEqual(thbMatches, ["THB"])
        let bahtMatches = Currencies.filterCurrencies(all, query: "baht").map(\.code)
        XCTAssertTrue(bahtMatches.contains("THB"))
        XCTAssertEqual(Currencies.filterCurrencies(all, query: "  ").count, all.count)
    }
}
