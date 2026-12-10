import Foundation

public enum FlareCurrencyFormat {
    /// The currency symbols the kit writes before an amount (R10); any other code goes after the number. One table for
    /// every amount (red packets read it too).
    public static let prefix = ["CNY": "¥", "USD": "$", "EUR": "€", "GBP": "£", "JPY": "JP¥", "HKD": "HK$"]

    /// Formats a decimal currency amount: the currency's symbol (or the code after the number), the integer
    /// part grouped by three, the fraction exactly as written. Never a Double. nil: not a plain non-negative decimal.
    public static func amountText(_ amount: String, currency: String) -> String? {
        let parts = amount.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 1 || parts.count == 2 else { return nil }
        let whole = parts[0]
        guard !whole.isEmpty, whole.utf8.allSatisfy({ (48...57).contains($0) }) else { return nil }
        var fraction: Substring?
        if parts.count == 2 {
            let f = parts[1]
            guard !f.isEmpty, f.count <= 18, f.utf8.allSatisfy({ (48...57).contains($0) }) else { return nil }
            fraction = f
        }
        var grouped = ""
        for (i, ch) in whole.enumerated() {
            if i > 0, (whole.count - i) % 3 == 0 { grouped.append(",") }
            grouped.append(ch)
        }
        let number = fraction.map { "\(grouped).\($0)" } ?? grouped
        let code = currency.trimmingCharacters(in: .whitespaces).uppercased()
        if let symbol = prefix[code] { return symbol + number }
        return code.isEmpty ? number : "\(number) \(code)"
    }
}
