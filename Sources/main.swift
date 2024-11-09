import Foundation
import AppKit

enum VAT {
    case vat
    case revenue
}

protocol ValueAddedTaxableDouble {
    func vat(_ vatRate: Int, _ calculatedValue: VAT) -> Double
}

protocol ValueAddedTaxableInt {
    func vat(_ vatRate: Int, _ calculatedValue: VAT) -> Int
}

extension Double: ValueAddedTaxableDouble {
    func vat(_ vatRate: Int, _ calculatedValue: VAT) -> Double {
        let vatRateDouble = Double(vatRate)
        switch calculatedValue {
        case .vat:
            return (self / (100.0 + vatRateDouble)) * vatRateDouble
        case .revenue:
            return (self / (100.0 + vatRateDouble)) * 100.0
        }
    }
}

extension Int: ValueAddedTaxableInt {
    func vat(_ vatRate: Int, _ calculatedValue: VAT) -> Int {
        let doubleValue = Double(self)
        let vatRateDouble = Double(vatRate)
        let result: Double
        
        switch calculatedValue {
        case .vat:
            result = (doubleValue / (100.0 + vatRateDouble)) * vatRateDouble
        case .revenue:
            result = (doubleValue / (100.0 + vatRateDouble)) * 100.0
        }
        
        return Int(result.rounded())
    }
}

// Function to round a Double and return an Int
func roundedToInt(_ value: Double) -> Int {
    return Int(value.rounded())
}

// Extension to round double to specified decimal places
extension Double {
    func rounded(toPlaces places: Int) -> Double {
        let divisor = pow(10.0, Double(places))
        return (self * divisor).rounded() / divisor
    }
}

func copyToClipboard(_ text: String) {
    let pasteboard = NSPasteboard.general
    pasteboard.clearContents()
    pasteboard.setString(text, forType: .string)
}

enum Alignment {
    case left
    case right
}

protocol Alignable {
    func align(_ side: Alignment,_ width: Int) -> String
}

extension String: Alignable {
    func align(_ side: Alignment,_ width: Int) -> String {
        let padding = max(0, width - self.count)

        switch side {
        case .left:
            let paddedText = self + String(repeating: ".", count: padding)
            return paddedText
        case .right:
            let paddedText = String(repeating: ".", count: padding) + self
            return paddedText
        }
    }
}

func getVAT(_ amount: Double,_ vat: Int = 21) -> String {
    var output = ""
    output.append("Amount: \(amount.rounded(toPlaces: 2))\n")
    output.append("VAT (\(vat)%): \(amount.vat(vat, .vat).rounded(toPlaces: 2))\n")
    output.append("Revenue / (Cost): \(amount.vat(vat, .revenue).rounded(toPlaces: 2))")
    copyToClipboard(output)
    return output
}

func run() {
    let args = CommandLine.arguments

    guard args.count > 1 else {
        print("invalid arg")
        return
    }
    
    if let amount = Double(args[1]) {
        if args.count > 2, let vat = Int(args[2]) {
            print(getVAT(amount, vat))
        } else {
        print(getVAT(amount))
        }
    } else {
        print("Could not parse argument to double")
    }
}

func main() {
    print("")
    run()
    print("")
}

main()


