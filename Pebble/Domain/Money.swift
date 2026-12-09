import Foundation

/// Amounts are integers in minor units (e.g. 12.50 -> 1250).
/// Conversion to and from decimal strings happens only here, at the input/display edges.
enum Money {
    /// Max safe JS integer so backups remain 100% lossless in the Pebble web PWA.
    static let maxSafeMinor: Int64 = 9_007_199_254_740_991

    private static func makeFormatter(currency: String, locale: Locale) -> NumberFormatter {
        let f = NumberFormatter()
        f.numberStyle = .currency
        f.locale = locale
        f.currencyCode = currency
        return f
    }

    /// Number of minor-unit digits for a currency (USD/THB 2, JPY 0, KWD 3).
    static func fractionDigits(for currency: String) -> Int {
        makeFormatter(currency: currency, locale: Locale(identifier: "en_US_POSIX")).maximumFractionDigits
    }

    static func formatAmount(_ minor: Int64, currency: String, locale: Locale = .current) -> String {
        let digits = fractionDigits(for: currency)
        let f = makeFormatter(currency: currency, locale: locale)
        let decimal = Decimal(minor) / pow10Decimal(digits)
        return f.string(from: NSDecimalNumber(decimal: decimal)) ?? "\(minor)"
    }

    static func currencySymbol(for currency: String, locale: Locale = .current) -> String {
        let f = makeFormatter(currency: currency, locale: locale)
        if let sym = f.currencySymbol, !sym.isEmpty {
            return sym
        }
        return currency
    }

    /// Parse what the user typed into minor units.
    /// Accepts `.` or `,` as the decimal separator, and treats a separator followed by
    /// exactly three digits as a thousands separator when the currency can't have three decimals
    /// (so "1,000" is 1000, not 1.000). Returns nil for anything invalid or <= 0.
    static func parseAmount(_ input: String, currency: String) -> Int64? {
        let stripped = String(input.unicodeScalars.filter { !CharacterSet.whitespacesAndNewlines.contains($0) })
        guard !stripped.isEmpty else { return nil }
        for scalar in stripped.unicodeScalars {
            let valid = (scalar >= "0" && scalar <= "9") || scalar == "." || scalar == ","
            if !valid { return nil }
        }

        let digits = fractionDigits(for: currency)
        let lastDot = stripped.lastIndex(of: ".")
        let lastComma = stripped.lastIndex(of: ",")
        let lastSep: String.Index?
        switch (lastDot, lastComma) {
        case let (a?, b?): lastSep = a > b ? a : b
        case let (a?, nil): lastSep = a
        case let (nil, b?): lastSep = b
        case (nil, nil): lastSep = nil
        }

        var intPart = stripped
        var fracPart = ""
        if let sep = lastSep {
            intPart = String(stripped[..<sep])
            fracPart = String(stripped[stripped.index(after: sep)...])
            if fracPart.count > digits {
                if fracPart.count != 3 { return nil }
                intPart += fracPart
                fracPart = ""
            }
        }

        intPart = intPart.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: "")
        if intPart.isEmpty && fracPart.isEmpty { return nil }

        let paddedFrac = fracPart + String(repeating: "0", count: max(0, digits - fracPart.count))
        let combined = (intPart.isEmpty ? "0" : intPart) + paddedFrac
        guard let minor = Int64(combined), minor > 0, minor <= maxSafeMinor else {
            return nil
        }
        return minor
    }

    /// Minor units -> an editable string, e.g. 1250 -> "12.50".
    static func toAmountInput(_ minor: Int64, currency: String) -> String {
        let digits = fractionDigits(for: currency)
        if digits == 0 { return String(minor) }
        let unit = pow10Int64(digits)
        let whole = minor / unit
        let frac = abs(minor % unit)
        let fracStr = String(frac)
        let padded = String(repeating: "0", count: max(0, digits - fracStr.count)) + fracStr
        return "\(whole).\(padded)"
    }

    /// Re-expresses minor units for a currency with a different number of decimals,
    /// keeping the number the user typed: 150000 (1,500.00) at 2 digits becomes
    /// 1500 at 0 digits. Going to fewer digits rounds half-up, and never below 1.
    static func rescaleMinor(_ minor: Int64, fromDigits: Int, toDigits: Int) -> Int64 {
        if toDigits == fromDigits { return minor }
        if toDigits > fromDigits {
            let factor = pow10Int64(toDigits - fromDigits)
            let (result, overflow) = minor.multipliedReportingOverflow(by: factor)
            return overflow ? maxSafeMinor : min(result, maxSafeMinor)
        }
        let factor = pow10Int64(fromDigits - toDigits)
        let half = factor / 2
        let rounded = (minor + half) / factor
        return max(1, rounded)
    }

    private static func pow10Int64(_ exp: Int) -> Int64 {
        var result: Int64 = 1
        for _ in 0..<max(0, exp) { result *= 10 }
        return result
    }

    private static func pow10Decimal(_ exp: Int) -> Decimal {
        var result = Decimal(1)
        for _ in 0..<max(0, exp) { result *= 10 }
        return result
    }
}
