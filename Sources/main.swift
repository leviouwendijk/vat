import Foundation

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

func getVAT(_ amount: Double) -> String {
    var output = ""
    output.append("Amount: \(amount)")
    output.append("VAT: \(amount.vat(21, .vat))")
    output.append("Revenue / (Cost): \(amount.vat(21, .revenue))")
    return output
}

func run() {
    print("")
    let args = CommandLine.arguments

    guard args.count > 2 else {
        print("invalid arg")
        return
    }
    
    if let amount = Double(args[1]) {
        print(getVAT(amount))
    } else {
        print("Could not parse argument to double")
    }
    print("")
}


