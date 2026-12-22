import Foundation

extension ExtractedReceipt {
    /// Confidence shared by every extractor, so rule-based and AI results are compared on one scale.
    /// 0.2 for each of merchant, date, total and items found, plus 0.2 when items + tax equal the total.
    /// `LineItem.price` is the full line amount (quantity already included).
    public static func score(merchant: String, date: Date?, items: [LineItem],
                             tax: Decimal?, total: Decimal?) -> Double {
        var score = 0.0
        if !merchant.isEmpty, merchant != "Unknown merchant" { score += 0.2 }
        if date != nil { score += 0.2 }
        if total != nil { score += 0.2 }
        if !items.isEmpty { score += 0.2 }
        if let total, !items.isEmpty {
            let sum = items.reduce(Decimal(0)) { $0 + $1.price } + (tax ?? 0)
            if abs(NSDecimalNumber(decimal: sum - total).doubleValue) < 0.011 { score += 0.2 }
        }
        return score
    }
}
