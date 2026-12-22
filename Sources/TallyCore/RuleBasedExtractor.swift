import Foundation

/// Deterministic receipt parser. It is the fallback when on-device AI is
/// unavailable, and the baseline the AI extractor is scored against.
public struct RuleBasedExtractor: ReceiptExtracting {
    public init() {}

    public func extract(from text: String) async throws -> ExtractedReceipt {
        parse(text)
    }

    // MARK: - Parsing

    func parse(_ text: String) -> ExtractedReceipt {
        let lines = text
            .split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }

        let merchant = Self.merchant(in: lines)
        let date = Self.date(in: lines)

        var items: [LineItem] = []
        var total: Decimal?
        var tax: Decimal?

        for line in lines {
            let lower = line.lowercased()
            guard let (label, amount) = Self.trailingAmount(in: line) else { continue }

            if lower.contains("subtotal") || lower.contains("sub total") { continue }
            if lower.contains("total") || lower.contains("amount due") || lower.contains("balance due") {
                total = amount
            } else if Self.taxWords.contains(where: { lower.contains($0) }) {
                tax = (tax ?? 0) + amount
            } else if Self.skipWords.contains(where: { lower.contains($0) }) {
                continue
            } else if !label.isEmpty {
                let (qty, name) = Self.quantityAndName(label)
                if !name.isEmpty { items.append(LineItem(name: name, quantity: qty, price: amount)) }
            }
        }

        let category = Self.category(merchant: merchant, items: items)

        var confidence = 0.0
        if merchant != "Unknown merchant" { confidence += 0.2 }
        if date != nil { confidence += 0.2 }
        if total != nil { confidence += 0.2 }
        if !items.isEmpty { confidence += 0.2 }
        if let total, !items.isEmpty {
            let sum = items.reduce(Decimal(0)) { $0 + $1.price } + (tax ?? 0)
            if abs(NSDecimalNumber(decimal: sum - total).doubleValue) < 0.011 { confidence += 0.2 }
        }

        return ExtractedReceipt(
            merchant: merchant, date: date, items: items, tax: tax,
            total: total, category: category, confidence: confidence
        )
    }

    // MARK: - Pieces

    static let taxWords = ["tax", "gst", "vat", "cgst", "sgst"]
    static let skipWords = ["change", "cash", "visa", "mastercard", "card", "tip", "discount", "rounding", "paid"]

    static func merchant(in lines: [String]) -> String {
        for line in lines.prefix(4) {
            let letters = line.filter(\.isLetter).count
            let digits = line.filter(\.isNumber).count
            guard letters >= 3, digits <= letters / 2, date(in: [line]) == nil else { continue }
            if line.lowercased().contains("receipt") || line.lowercased().contains("invoice") { continue }
            return line
        }
        return "Unknown merchant"
    }

    /// Splits "Latte   4.50" into ("Latte", 4.50). The amount must be at the end of the line.
    static func trailingAmount(in line: String) -> (String, Decimal)? {
        guard let match = line.firstMatch(of: /^(.*?)[\s:]*[$€£₹]?\s*(\d{1,3}(?:,\d{3})*|\d+)\.(\d{2})\s*$/) else {
            return nil
        }
        let whole = match.2.replacingOccurrences(of: ",", with: "")
        guard let amount = Decimal(string: "\(whole).\(match.3)", locale: Locale(identifier: "en_US_POSIX")) else {
            return nil
        }
        let label = String(match.1)
            .trimmingCharacters(in: CharacterSet(charactersIn: " :.-*$€£₹"))
        return (label, amount)
    }

    static func quantityAndName(_ label: String) -> (Int, String) {
        if let m = label.firstMatch(of: /^(\d{1,2})\s*[xX]?\s+(.+)$/), let q = Int(m.1), q > 0 {
            return (q, String(m.2))
        }
        return (1, label)
    }

    private static let dateFormats: [(Regex<AnyRegexOutput>, String)] = {
        let table: [(String, String)] = [
            (#"\d{4}-\d{2}-\d{2}"#, "yyyy-MM-dd"),
            (#"\d{1,2}/\d{1,2}/\d{4}"#, "dd/MM/yyyy"),
            (#"\d{1,2}-\d{1,2}-\d{4}"#, "dd-MM-yyyy"),
            (#"\d{1,2} [A-Za-z]{3} \d{4}"#, "d MMM yyyy"),
            (#"[A-Za-z]{3} \d{1,2}, \d{4}"#, "MMM d, yyyy"),
        ]
        return table.compactMap { pattern, format in
            (try? Regex(pattern)).map { ($0, format) }
        }
    }()

    static func date(in lines: [String]) -> Date? {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        for line in lines {
            for (regex, format) in dateFormats {
                guard let match = line.firstMatch(of: regex) else { continue }
                formatter.dateFormat = format
                if let date = formatter.date(from: String(line[match.range])) { return date }
            }
        }
        return nil
    }

    static let categoryKeywords: [(SpendingCategory, [String])] = [
        (.coffee, ["coffee", "cafe", "café", "latte", "espresso", "cappuccino", "starbucks", "roasters"]),
        (.groceries, ["grocery", "groceries", "supermarket", "mart", "market", "fresh", "bread", "milk", "eggs"]),
        (.dining, ["restaurant", "diner", "kitchen", "grill", "pizza", "burger", "bistro", "biryani", "thali"]),
        (.transport, ["uber", "ola", "taxi", "fuel", "petrol", "diesel", "metro", "parking"]),
        (.health, ["pharmacy", "chemist", "clinic", "hospital", "medical", "dental"]),
        (.entertainment, ["cinema", "movie", "theatre", "concert", "games"]),
        (.utilities, ["electric", "water", "broadband", "internet", "mobile recharge"]),
        (.travel, ["hotel", "airline", "airways", "flight", "railway", "resort"]),
        (.shopping, ["store", "mall", "fashion", "apparel", "electronics", "books"]),
    ]

    static func category(merchant: String, items: [LineItem]) -> SpendingCategory {
        let haystack = ([merchant] + items.map(\.name)).joined(separator: " ").lowercased()
        var best: (SpendingCategory, Int)?
        for (category, words) in categoryKeywords {
            let hits = words.filter { haystack.contains($0) }.count
            if hits > 0, hits > (best?.1 ?? 0) { best = (category, hits) }
        }
        return best?.0 ?? .other
    }
}
