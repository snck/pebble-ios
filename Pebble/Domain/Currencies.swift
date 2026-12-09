import Foundation

struct CurrencyOption: Identifiable, Equatable, Hashable, Sendable {
    var id: String { code }
    let code: String
    let name: String
}

enum Currencies {
    private static let euroRegions: [String] = [
        "AT", "BE", "CY", "DE", "EE", "ES", "FI", "FR", "GR", "HR", "IE", "IT", "LT",
        "LU", "LV", "MT", "NL", "PT", "SI", "SK",
    ]

    private static let regionCurrency: [String: String] = {
        var map: [String: String] = [
            "AE": "AED", "AR": "ARS", "AU": "AUD", "BR": "BRL", "CA": "CAD", "CH": "CHF", "CL": "CLP",
            "CN": "CNY", "CO": "COP", "CZ": "CZK", "DK": "DKK", "EG": "EGP", "GB": "GBP", "HK": "HKD",
            "HU": "HUF", "ID": "IDR", "IL": "ILS", "IN": "INR", "JP": "JPY", "KE": "KES", "KR": "KRW",
            "MX": "MXN", "MY": "MYR", "NG": "NGN", "NO": "NOK", "NZ": "NZD", "PH": "PHP", "PL": "PLN",
            "RU": "RUB", "SA": "SAR", "SE": "SEK", "SG": "SGD", "TH": "THB", "TR": "TRY", "TW": "TWD",
            "UA": "UAH", "US": "USD", "VN": "VND", "ZA": "ZAR",
        ]
        for r in euroRegions {
            map[r] = "EUR"
        }
        return map
    }()

    /// Maps a BCP-47 locale identifier to its default ISO 4217 currency code, falling back to USD.
    static func defaultCurrency(localeIdentifier: String = Locale.current.identifier) -> String {
        let trimmed = localeIdentifier.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !trimmed.contains(" ") else { return "USD" }

        let locale = Locale(identifier: trimmed)
        if let explicitRegion = locale.region?.identifier.uppercased(),
           let currency = regionCurrency[explicitRegion] {
            return currency
        }
        let maximal = Locale.Language(identifier: trimmed).maximalIdentifier
        if let maxRegion = Locale(identifier: maximal).region?.identifier.uppercased(),
           let currency = regionCurrency[maxRegion] {
            return currency
        }
        return "USD"
    }

    static let knownISOCurrencyCodes: Set<String> = {
        Set(Locale.Currency.isoCurrencies.map { $0.identifier.uppercased() })
    }()

    static func isValidCurrencyCode(_ code: String) -> Bool {
        guard code.utf8.count == 3 else { return false }
        for b in code.utf8 where b < UInt8(ascii: "A") || b > UInt8(ascii: "Z") {
            return false
        }
        return knownISOCurrencyCodes.contains(code)
    }

    /// Every ISO currency known to Foundation, with localized names, sorted by localized name.
    static func listCurrencies(locale: Locale = .current) -> [CurrencyOption] {
        Locale.Currency.isoCurrencies
            .map { currency in
                let code = currency.identifier.uppercased()
                let name = locale.localizedString(forCurrencyCode: code) ?? code
                return CurrencyOption(code: code, name: name)
            }
            .sorted { a, b in
                let cmp = a.name.compare(b.name, options: [.caseInsensitive, .diacriticInsensitive], locale: locale)
                if cmp != .orderedSame { return cmp == .orderedAscending }
                return a.code < b.code
            }
    }

    /// Case-insensitive match on ISO code or localized name.
    static func filterCurrencies(_ options: [CurrencyOption], query: String) -> [CurrencyOption] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty { return options }
        return options.filter { option in
            option.code.lowercased().contains(q) || option.name.lowercased().contains(q)
        }
    }

    static func localizedName(for code: String, locale: Locale = .current) -> String {
        locale.localizedString(forCurrencyCode: code) ?? code
    }
}
