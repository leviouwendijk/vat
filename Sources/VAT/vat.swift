import Foundation

/// Value-added tax on an amount, in `Decimal` throughout: money never goes through `Double`.
///
/// An amount is one of three things (the `Basis`): the gross price (VAT included), the net
/// price (VAT excluded) or the VAT itself. `split` derives the other two and rounds once, to
/// cents by default; the parts always add up exactly (gross = net + VAT).
public enum VAT {
    /// What a given amount is.
    public enum Basis: String, CaseIterable, Sendable {
        case gross, net, vat
    }

    /// A rate in percent (`21`, `9`, `0`), from 0 up to (not including) 100.
    public struct Rate: Sendable, Hashable, CustomStringConvertible {
        public let percent: Decimal

        public init(_ percent: Decimal) throws(VATError) {
            guard percent >= 0, percent < 100 else { throw .invalid_rate("\(percent)") }
            self.percent = percent
        }

        /// `21`, `21%`, `9,5` or `9.5`.
        public init(parsing text: String) throws(VATError) {
            var trimmed = text.trimmingCharacters(in: .whitespaces)
            if trimmed.hasSuffix("%") { trimmed.removeLast() }
            guard let value = try? VAT.amount(trimmed) else { throw .invalid_rate(text) }
            try self.init(value)
        }

        public static let standard = try! Rate(21)
        public static let reduced = try! Rate(9)

        public var description: String { "\(VAT.format(percent, places: nil))%" }
    }

    public struct Split: Sendable, Equatable {
        public let gross: Decimal
        public let net: Decimal
        public let vat: Decimal
        public let rate: Rate

        public func value(_ basis: Basis) -> Decimal {
            switch basis {
            case .gross: gross
            case .net: net
            case .vat: vat
            }
        }
    }

    /// The three parts of `amount` (which is `basis`) at `rate`, rounded half away from zero
    /// to `places` decimals.
    public static func split(
        _ amount: Decimal,
        rate: Rate = .standard,
        basis: Basis = .gross,
        places: Int = 2
    ) throws(VATError) -> Split {
        let hundred = Decimal(100)
        let given = round(amount, places)
        switch basis {
        case .gross:
            let vat = round(given * rate.percent / (hundred + rate.percent), places)
            return Split(gross: given, net: given - vat, vat: vat, rate: rate)
        case .net:
            let vat = round(given * rate.percent / hundred, places)
            return Split(gross: given + vat, net: given, vat: vat, rate: rate)
        case .vat:
            guard rate.percent > 0 else { throw .vat_without_rate }
            let net = round(given * hundred / rate.percent, places)
            return Split(gross: net + given, net: net, vat: given, rate: rate)
        }
    }

    /// An amount as people write it: `121`, `121.5`, `121,50`, `€ 1.234,56`, `1,234.56`, `-10`.
    ///
    /// - With both `.` and `,`, the last one is the decimal separator and the other groups thousands.
    /// - A single `.` or `,` is the decimal separator (`1,234` is 1.234, as written in Dutch).
    /// - The same separator more than once groups thousands (`1.234.567`).
    /// Groups after the first have exactly three digits.
    public static func amount(_ text: String) throws(VATError) -> Decimal {
        var cleaned = text
        for symbol in ["€", "EUR", "eur", " ", "\u{00A0}"] {
            cleaned = cleaned.replacingOccurrences(of: symbol, with: "")
        }
        let negative = cleaned.hasPrefix("-")
        if negative { cleaned.removeFirst() }
        guard !cleaned.isEmpty, cleaned.allSatisfy({ $0.isASCII && ($0.isNumber || $0 == "." || $0 == ",") }) else {
            throw .invalid_amount(text)
        }

        let dots = cleaned.filter { $0 == "." }.count
        let commas = cleaned.filter { $0 == "," }.count
        let decimal: Character?
        let grouping: Character?
        switch (dots, commas) {
        case (0, 0): (decimal, grouping) = (nil, nil)
        case (_, 0): (decimal, grouping) = dots == 1 ? (".", nil) : (nil, ".")
        case (0, _): (decimal, grouping) = commas == 1 ? (",", nil) : (nil, ",")
        default:
            let dotIsLast = cleaned.lastIndex(of: ".")! > cleaned.lastIndex(of: ",")!
            (decimal, grouping) = dotIsLast ? (".", ",") : (",", ".")
        }

        var integer = Substring(cleaned)
        var fraction: Substring = ""
        if let decimal {
            let index = cleaned.lastIndex(of: decimal)!
            guard cleaned.filter({ $0 == decimal }).count == 1 else { throw .invalid_amount(text) }
            integer = cleaned[..<index]
            fraction = cleaned[cleaned.index(after: index)...]
        }
        if let grouping {
            let groups = integer.split(separator: grouping, omittingEmptySubsequences: false)
            guard let first = groups.first, (1...3).contains(first.count), groups.dropFirst().allSatisfy({ $0.count == 3 }) else {
                throw .invalid_amount(text)
            }
            integer = Substring(groups.joined())
        }
        guard !(integer.isEmpty && fraction.isEmpty), integer.allSatisfy(\.isNumber), fraction.allSatisfy(\.isNumber),
              let value = Decimal(string: (integer.isEmpty ? "0" : String(integer)) + (fraction.isEmpty ? "" : "." + fraction), locale: Locale(identifier: "en_US_POSIX"))
        else { throw .invalid_amount(text) }
        return negative ? -value : value
    }

    /// `1234.50` (or `1234,50` with `comma`); `places` nil keeps the value's own decimals.
    public static func format(_ value: Decimal, places: Int? = 2, comma: Bool = false) -> String {
        var number = value
        if let places { number = round(value, places) }
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = false
        formatter.minimumFractionDigits = places ?? 0
        formatter.maximumFractionDigits = places ?? 20
        let text = formatter.string(from: number as NSDecimalNumber) ?? "\(number)"
        return comma ? text.replacingOccurrences(of: ".", with: ",") : text
    }

    static func round(_ value: Decimal, _ places: Int) -> Decimal {
        var input = value
        var output = Decimal()
        NSDecimalRound(&output, &input, places, .plain)
        return output
    }
}

public enum VATError: Error, Sendable, Equatable, LocalizedError {
    case invalid_amount(String)
    case invalid_rate(String)
    case vat_without_rate

    public var errorDescription: String? {
        switch self {
        case .invalid_amount(let text): "'\(text)' isn't an amount (121, 121.50, 121,50, € 1.234,56)."
        case .invalid_rate(let text): "'\(text)' isn't a VAT rate in percent, from 0 below 100 (21, 9, 9.5)."
        case .vat_without_rate: "At a 0% rate a VAT amount says nothing about the net amount."
        }
    }
}
