import Arguments
import Foundation
import VAT

@main
enum VATMain {
    static func main() async {
        await VATCommand.main()
    }
}

enum VATCommand: BoundArgumentCommand {
    static let name = "vat"

    struct Options: ArgumentGroup {
        @Args("amounts", help: "Amounts (121, 121,50, € 1.234,56; a single , or . is the decimal separator). Without amounts, each line on stdin is one.")
        var amounts: [String]

        @Opt("rate", short: "r", help: "VAT rate in percent; 21 by default (9 for the reduced rate).")
        var rate: String?

        @Opt("from", short: "f", help: "What the amounts are: gross (VAT included, default), net or vat.")
        var from: String?

        @Opt("field", help: "Print only this part: gross, net or vat.")
        var field: String?

        @Flag("json", help: "One JSON object per amount.")
        var json: Bool

        @Flag("tsv", help: "gross, net, vat, rate, tab-separated (the default for stdin).")
        var tsv: Bool

        @Flag("comma", short: "c", help: "Write decimals with a comma (121,00).")
        var comma: Bool

        init() {}
    }

    static func components() throws -> [CommandComponentLowerable] {
        [
            about("Gross, VAT and net for an amount: vat 121 (21% included), vat 100 -f net, vat 9 -f vat -r 9. Pipe it on: vat 121 --field net | pbcopy."),
            try params(Options.self),
        ]
    }

    enum Format {
        case human, field(VAT.Basis), tsv, json
    }

    static func run(_ options: Options, invocation: ParsedInvocation) async throws {
        let rate = try options.rate.map { try VAT.Rate(parsing: $0) } ?? .standard
        let given = try parseBasis(options.from, option: "--from") ?? .gross
        let field = try parseBasis(options.field, option: "--field")
        let piped = options.amounts.isEmpty
        guard !piped || isatty(STDIN_FILENO) == 0 else {
            throw ArgumentValidationError("Give an amount (vat 121), several, or lines of amounts on stdin.")
        }
        let format: Format = field.map { .field($0) } ?? (options.json ? .json : options.tsv || piped || options.amounts.count > 1 ? .tsv : .human)

        var texts = options.amounts
        if piped {
            var lines: [String] = []
            while let line = readLine() { lines.append(line) }
            texts = lines
        }

        var failed = false
        for (index, text) in texts.enumerated() {
            guard !text.trimmingCharacters(in: .whitespaces).isEmpty else { continue }
            do {
                let split = try VAT.split(try VAT.amount(text), rate: rate, basis: given)
                print(render(split, format, comma: options.comma))
            } catch {
                failed = true
                let place = piped ? "line \(index + 1): " : ""
                FileHandle.standardError.write(Data("vat: \(place)\(error.localizedDescription)\n".utf8))
            }
        }
        if failed { exit(1) }
    }

    static func parseBasis(_ text: String?, option: String) throws -> VAT.Basis? {
        guard let text else { return nil }
        guard let basis = VAT.Basis(rawValue: text.lowercased()) else {
            throw ArgumentValidationError("\(option) takes gross, net or vat, not '\(text)'.")
        }
        return basis
    }

    static func render(_ split: VAT.Split, _ format: Format, comma: Bool) -> String {
        let money = { (value: Decimal) in VAT.format(value, comma: comma) }
        switch format {
        case .field(let basis):
            return money(split.value(basis))
        case .tsv:
            return [money(split.gross), money(split.net), money(split.vat), VAT.format(split.rate.percent, places: nil, comma: comma)]
                .joined(separator: "\t")
        case .json:
            return "{\"gross\":\(VAT.format(split.gross)),\"net\":\(VAT.format(split.net)),\"vat\":\(VAT.format(split.vat)),\"rate\":\(VAT.format(split.rate.percent, places: nil))}"
        case .human:
            let values = [money(split.gross), money(split.vat), money(split.net)]
            let width = values.map(\.count).max() ?? 0
            let pad = { (text: String) in String(repeating: " ", count: width - text.count) + text }
            return """
            gross  \(pad(values[0]))
            vat    \(pad(values[1]))  \(split.rate)
            net    \(pad(values[2]))
            """
        }
    }
}
