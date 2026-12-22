import Foundation

/// Deterministic receipt parser. It is the fallback when on-device AI is
/// unavailable, and the baseline the AI extractor is scored against.
///
/// Handles printed till receipts and app order summaries (food delivery, quick commerce):
/// amounts with or without decimals, item totals, delivery and platform fees, GST,
/// coupons and a grand total.
public struct RuleBasedExtractor: ReceiptExtracting {
    public init() {}

    public func extract(from text: String) async throws -> ExtractedReceipt {
        parse(text)
    }

    // MARK: - Parsing

    /// Everything about a receipt that does not change between parsing attempts.
    private struct Context {
        let lines: [String]
        let kinds: [LineKind]
        let brand: KnownMerchant?
        let merchant: String
        let date: Date?
        let text: String
    }

    func parse(_ text: String) -> ExtractedReceipt {
        let lines = text
            .split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        let brand = KnownMerchants.detect(in: text)
        let context = Context(
            lines: lines,
            kinds: lines.map { Self.classify($0.lowercased()) },
            brand: brand,
            merchant: brand?.name ?? Self.merchant(in: lines),
            date: Self.date(in: lines),
            text: text
        )

        let plain = build(context, stripped: [])
        if plain.confidence >= 1.0 { return plain }

        // Text recognition reads the rupee sign as 7, 2, R, $ or drops it, and the reading
        // differs from line to line. Try dropping a leading 7 or 2 on each ambiguous line, and
        // keep the combination whose items, fees and total agree best.
        let ambiguous = lines.indices.filter { Self.hasAmbiguousRupee(lines[$0]) }
        guard !ambiguous.isEmpty else { return plain }

        var best = (receipt: plain, gap: Self.gap(plain), strips: 0)
        for stripped in Self.subsets(of: ambiguous) where !stripped.isEmpty {
            let candidate = build(context, stripped: stripped)
            let gap = Self.gap(candidate)
            let better: Bool
            if candidate.confidence > best.receipt.confidence + 1e-9 {
                better = true
            } else if abs(candidate.confidence - best.receipt.confidence) <= 1e-9 {
                better = gap < best.gap - 0.5 || (abs(gap - best.gap) <= 0.5 && stripped.count < best.strips)
            } else {
                better = false
            }
            if better { best = (candidate, gap, stripped.count) }
        }
        return best.receipt
    }

    /// How far items plus fees are from the total. Large when there is nothing to compare.
    private static func gap(_ r: ExtractedReceipt) -> Double {
        guard let total = r.total, !r.items.isEmpty else { return .greatestFiniteMagnitude }
        let sum = r.items.reduce(Decimal(0)) { $0 + $1.price } + (r.tax ?? 0)
        return abs(NSDecimalNumber(decimal: sum - total).doubleValue)
    }

    private static func subsets(of indices: [Int]) -> [Set<Int>] {
        guard indices.count <= 10 else { return [[], Set(indices)] }   // too many: all or nothing
        return (0..<(1 << indices.count)).map { mask in
            Set(indices.enumerated().filter { mask & (1 << $0.offset) != 0 }.map(\.element))
        }
    }

    private func build(_ c: Context, stripped: Set<Int>) -> ExtractedReceipt {
        var items: [LineItem] = []
        var total: Decimal?
        var extras: Decimal = 0          // taxes and fees, minus discounts
        var sawExtras = false
        var sawRounding = false

        for (index, line) in c.lines.enumerated() {
            let kind = c.kinds[index]
            if kind == .ignore { continue }
            // Bare integers (no currency symbol, no decimals) only count on total and fee lines.
            guard let (label, amount) = Self.trailingAmount(
                in: line, allowBare: kind != .item, stripLeadingDigit: stripped.contains(index)
            ) else { continue }

            switch kind {
            case .ignore, .subtotal:
                continue
            case .total:
                total = abs(amount)
            case .fee:
                extras += amount
                sawExtras = true
                if line.lowercased().contains("round") { sawRounding = true }
            case .discount:
                extras -= abs(amount)
                sawExtras = true
            case .item:
                guard label.contains(where: \.isLetter) else { continue }
                let (quantity, name) = Self.quantityAndName(label)
                if !name.isEmpty { items.append(LineItem(name: name, quantity: quantity, price: abs(amount))) }
            }
        }

        let tax: Decimal? = sawExtras ? extras : nil
        let confidence = ExtractedReceipt.score(
            merchant: c.merchant, date: c.date, items: items, tax: tax, total: total,
            tolerance: sawRounding ? 1.0 : 0.011
        )
        return ExtractedReceipt(
            merchant: c.merchant, date: c.date, items: items, tax: tax, total: total,
            category: Self.category(brand: c.brand, merchant: c.merchant, items: items, text: c.text),
            confidence: confidence
        )
    }

    // MARK: - Line classification

    enum LineKind { case item, subtotal, total, fee, discount, ignore }

    private static func matches(_ pattern: String, _ text: String) -> Bool {
        text.range(of: pattern, options: .regularExpression) != nil
    }

    static func classify(_ lower: String) -> LineKind {
        if matches(#"\b(savings?|saved|you save|cashback|rewards?)\b"#, lower) { return .ignore }
        if matches(#"\b(sub ?total|items? total|item\(s\) total|cart value|food total)\b"#, lower) { return .subtotal }
        if matches(#"\b(grand total|bill total|total payable|net payable|amount payable|amount due|balance due|to pay|total amount|total paid|amount paid|order total|total)\b"#, lower) { return .total }
        if matches(#"\b(discounts?|coupons?|promo(code)?|vouchers?|offers?)\b"#, lower) { return .discount }
        if matches(#"\b(change|cash|visa|mastercard|cards?|paid via|upi|tendered|payment)\b"#, lower) { return .ignore }
        if matches(#"\b(tax(es)?|gst|cgst|sgst|igst|vat|cess|fees?|charges?|surcharge|delivery|handling|packaging|platform|service|tips?|round(ing)? ?off)\b"#, lower) { return .fee }
        return .item
    }

    // MARK: - Pieces

    private static let junkStart = #"^(order|bill|invoice|receipt|tax invoice|cash memo|summary|details|payment|thank|delivered|ordered|date|time|total|your|view|help|track)"#

    static func merchant(in lines: [String]) -> String {
        for line in lines.prefix(8) {
            let lower = line.lowercased()
            let letters = line.filter(\.isLetter).count
            let digits = line.filter(\.isNumber).count
            guard letters >= 3, digits <= letters / 2, date(in: [line]) == nil else { continue }
            if matches(junkStart, lower) || lower.contains("receipt") || lower.contains("invoice") { continue }
            return line
        }
        return "Unknown merchant"
    }

    private static func matchAmount(_ line: String)
        -> (label: String, symbol: Bool, whole: String, fraction: String?)? {
        guard let m = line.firstMatch(
            of: /^(.*?)[\s:]*(₹|\$|€|£|Rs\.?|INR|R(?=\d))?\s*(\d{1,3}(?:,\d{2,3})*|\d+)(?:\.(\d{1,2}))?\s*$/
        ) else { return nil }
        return (String(m.1), m.2 != nil, String(m.3).replacingOccurrences(of: ",", with: ""), m.4.map(String.init))
    }

    /// A trailing whole number with no currency symbol that starts with 7 or 2: possibly a misread "₹".
    static func hasAmbiguousRupee(_ line: String) -> Bool {
        guard let m = matchAmount(line), !m.symbol, m.fraction == nil, m.whole.count >= 2 else { return false }
        return m.whole.first == "7" || m.whole.first == "2"
    }

    /// Splits "Latte   4.50" or "Paneer Tikka ₹250" into (label, amount). The amount must end the line.
    /// Without `allowBare`, the number needs a currency symbol or decimals, which keeps order
    /// numbers, times and table numbers out of the items. `stripLeadingDigit` reads a leading 7 or 2
    /// as a misrecognised rupee sign.
    static func trailingAmount(in line: String, allowBare: Bool, stripLeadingDigit: Bool = false) -> (String, Decimal)? {
        guard let m = matchAmount(line) else { return nil }
        var hasSymbol = m.symbol
        var whole = m.whole
        if stripLeadingDigit, !hasSymbol, m.fraction == nil, whole.count >= 2, whole.first == "7" || whole.first == "2" {
            whole.removeFirst()
            hasSymbol = true
        }
        guard allowBare || hasSymbol || m.fraction != nil else { return nil }

        let text = m.fraction.map { "\(whole).\($0)" } ?? whole
        guard var amount = Decimal(string: text, locale: Locale(identifier: "en_US_POSIX")) else { return nil }

        let rawLabel = m.label.trimmingCharacters(in: .whitespaces)
        if rawLabel.hasSuffix("-") || rawLabel.hasSuffix("−") { amount = -amount }
        let label = rawLabel.trimmingCharacters(in: CharacterSet(charactersIn: " :.-−*$€£₹"))
        return (label, amount)
    }

    static func quantityAndName(_ label: String) -> (Int, String) {
        if let m = label.firstMatch(of: /^(\d{1,2})\s*[xX×]?\s+(.+)$/), let q = Int(m.1), q > 0 {
            return (q, String(m.2))
        }
        if let m = label.firstMatch(of: /^(.+?)\s*[xX×]\s*(\d{1,2})$/), let q = Int(m.2), q > 0 {
            return (q, String(m.1))
        }
        return (1, label)
    }

    private static let dateFormats: [(Regex<AnyRegexOutput>, String)] = {
        let table: [(String, String)] = [
            (#"\d{4}-\d{2}-\d{2}"#, "yyyy-MM-dd"),
            (#"\d{1,2}/\d{1,2}/\d{4}"#, "dd/MM/yyyy"),
            (#"\d{1,2}-\d{1,2}-\d{4}"#, "dd-MM-yyyy"),
            (#"\d{1,2} [A-Za-z]{3} \d{4}"#, "d MMM yyyy"),
            (#"\d{1,2} [A-Za-z]{4,9} \d{4}"#, "d MMMM yyyy"),
            (#"[A-Za-z]{3} \d{1,2}, \d{4}"#, "MMM d, yyyy"),
            (#"[A-Za-z]{4,9} \d{1,2}, \d{4}"#, "MMMM d, yyyy"),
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

    // MARK: - Category

    static let categoryKeywords: [(SpendingCategory, [String])] = [
        (.coffee, ["coffee", "cafe", "café", "latte", "espresso", "cappuccino", "roasters", "chai"]),
        (.groceries, ["grocery", "groceries", "supermarket", "mart", "market", "fresh", "bread", "milk", "eggs",
                      "vegetables", "fruits", "atta", "onion", "tomato", "potato", "sugar"]),
        (.dining, ["restaurant", "diner", "kitchen", "grill", "pizza", "burger", "bistro", "biryani", "thali",
                   "paneer", "dosa", "idli", "chicken", "mutton", "noodles", "fries", "pasta", "sandwich", "tikka",
                   "naan", "roti", "paratha", "curry", "momos", "kebab", "wrap", "manchurian", "lassi", "brownie",
                   "ice cream", "fried rice", "dhaba", "bakery", "cloud kitchen"]),
        (.transport, ["uber", "ola", "taxi", "cab", "fuel", "petrol", "diesel", "metro", "parking", "toll", "auto"]),
        (.health, ["pharmacy", "chemist", "clinic", "hospital", "medical", "dental", "diagnostics", "lab"]),
        (.entertainment, ["cinema", "movie", "theatre", "concert", "games", "tickets"]),
        (.utilities, ["electric", "electricity", "water", "broadband", "internet", "recharge", "gas"]),
        (.travel, ["hotel", "airline", "airways", "flight", "railway", "resort", "hostel"]),
        (.shopping, ["store", "mall", "fashion", "apparel", "electronics", "books", "clothing"]),
    ]

    /// Phrases that give a type of app order away even when no brand name is on the screen.
    static let cuePhrases: [(SpendingCategory, [String])] = [
        (.dining, ["platform fee", "delivery partner", "packaging charge", "restaurant charges", "restaurant packaging"]),
        (.groceries, ["handling charge", "small cart fee"]),
    ]

    static func category(brand: KnownMerchant?, merchant: String, items: [LineItem], text: String) -> SpendingCategory {
        if let brand { return brand.category }
        let haystack = ([merchant] + items.map(\.name)).joined(separator: " ").lowercased()
        let tokens = Set(haystack.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init))
        let lowerText = text.lowercased()

        var best: (SpendingCategory, Int)?
        for (category, words) in categoryKeywords {
            var hits = words.filter { word in
                word.contains(" ") ? haystack.contains(word) : (tokens.contains(word) || tokens.contains(word + "s"))
            }.count
            for (cueCategory, cues) in cuePhrases where cueCategory == category {
                hits += cues.filter { lowerText.contains($0) }.count * 2
            }
            if hits > 0, hits > (best?.1 ?? 0) { best = (category, hits) }
        }
        return best?.0 ?? .other
    }
}
