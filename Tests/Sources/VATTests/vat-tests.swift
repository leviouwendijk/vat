import Foundation
import Testing
import VAT

@main
enum VATTestCLI {
    static func main() async {
        let output = ClosureTestTextOutput { text in
            FileHandle.standardOutput.write(Data(text.utf8))
        }
        let reporter = PlainTextTestReporter(verbose: CommandLine.arguments.contains("--verbose"), output: output)
        let result = await TestRunner.run(suite, sink: reporter)
        Foundation.exit(result.isFailure ? 1 : 0)
    }

    static func decimal(_ text: String) -> Decimal {
        Decimal(string: text, locale: Locale(identifier: "en_US_POSIX"))!
    }

    static let suite = TestSuite("vat", title: "vat: amounts, splits and formats") {
        Test("amounts as people write them") {
            let cases: [(String, String)] = [
                ("121", "121"), ("121.5", "121.5"), ("121,50", "121.5"), ("€ 1.234,56", "1234.56"),
                ("1,234.56", "1234.56"), ("1.234.567", "1234567"), ("1,234", "1.234"), ("-10", "-10"),
                ("EUR 99", "99"), (",5", "0.5"), ("1 234,00", "1234"),
            ]
            for (text, expected) in cases {
                try Expect.equal(try VAT.amount(text), decimal(expected), "'\(text)'")
            }
            for bad in ["", "abc", "1.2.3,4.5", "12,34,5", "1.23.456", "€", "1,2,3", "--1", "1e5"] {
                try Expect.throwsError("'\(bad)' is refused") { _ = try VAT.amount(bad) }
            }
        }

        Test("splits from gross, net and VAT add up exactly") {
            let gross = try VAT.split(decimal("121"))
            try Expect.equal([gross.gross, gross.net, gross.vat], [decimal("121"), decimal("100"), decimal("21")], "121 gross at 21%")
            let odd = try VAT.split(decimal("99.99"))
            try Expect.equal(odd.vat, decimal("17.35"), "99.99 gross: 17.353… rounds to 17.35")
            try Expect.equal(odd.net + odd.vat, odd.gross, "the parts add up")
            let net = try VAT.split(decimal("100"), basis: .net)
            try Expect.equal([net.gross, net.vat], [decimal("121"), decimal("21")], "100 net")
            let vat = try VAT.split(decimal("9"), rate: try VAT.Rate(9), basis: .vat)
            try Expect.equal([vat.net, vat.gross], [decimal("100"), decimal("109")], "9 VAT at 9%")
            let half = try VAT.split(decimal("0.125"), rate: try VAT.Rate(0), basis: .net)
            try Expect.equal(half.gross, decimal("0.13"), "half a cent rounds away from zero")
            try Expect.throwsError("VAT at 0%") { _ = try VAT.split(decimal("5"), rate: try VAT.Rate(0), basis: .vat) }
        }

        Test("rates") {
            try Expect.equal(try VAT.Rate(parsing: "9%").percent, decimal("9"), "with a percent sign")
            try Expect.equal(try VAT.Rate(parsing: "9,5").percent, decimal("9.5"), "decimal comma")
            try Expect.equal(VAT.Rate.standard.description, "21%", "described")
            for bad in ["100", "-1", "x"] {
                try Expect.throwsError("rate '\(bad)'") { _ = try VAT.Rate(parsing: bad) }
            }
        }

        Test("formatting") {
            try Expect.equal(VAT.format(decimal("1234.5")), "1234.50", "two places, no grouping")
            try Expect.equal(VAT.format(decimal("1234.5"), comma: true), "1234,50", "decimal comma")
            try Expect.equal(VAT.format(decimal("9.5"), places: nil), "9.5", "own decimals")
            try Expect.equal(VAT.format(decimal("-3")), "-3.00", "negative")
        }
    }
}
