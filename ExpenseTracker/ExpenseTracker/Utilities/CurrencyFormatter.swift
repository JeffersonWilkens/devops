import Foundation

struct CurrencyFormatter {
    static let brl: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .currency
        f.locale = Locale(identifier: "pt_BR")
        f.currencyCode = "BRL"
        f.currencySymbol = "R$"
        f.maximumFractionDigits = 2
        f.minimumFractionDigits = 2
        return f
    }()

    static func string(from value: Double) -> String {
        brl.string(from: NSNumber(value: value)) ?? "R$ 0,00"
    }

    static func value(from string: String) -> Double? {
        let cleaned = string
            .replacingOccurrences(of: "R$", with: "")
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: ".", with: "")
            .replacingOccurrences(of: ",", with: ".")
            .trimmingCharacters(in: .whitespaces)
        return Double(cleaned)
    }
}
