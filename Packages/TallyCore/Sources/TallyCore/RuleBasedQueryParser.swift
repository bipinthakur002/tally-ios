import Foundation

/// Turns a plain-English question into a `SpendingQuery` without any AI.
/// The on-device model handles harder phrasing; this keeps the app useful everywhere.
public struct RuleBasedQueryParser: Sendable {
    public var calendar: Calendar

    public init(calendar: Calendar = .current) {
        self.calendar = calendar
    }

    private static let months = [
        "january", "february", "march", "april", "may", "june",
        "july", "august", "september", "october", "november", "december",
    ]

    private static let categoryWords: [(SpendingCategory, [String])] = [
        (.coffee, ["coffee", "cafe", "latte"]),
        (.groceries, ["grocery", "groceries", "supermarket"]),
        (.dining, ["dining", "restaurant", "restaurants", "eating out", "food"]),
        (.transport, ["transport", "taxi", "fuel", "petrol"]),
        (.health, ["health", "pharmacy", "medical"]),
        (.shopping, ["shopping", "clothes"]),
        (.entertainment, ["entertainment", "movies", "cinema"]),
        (.utilities, ["utilities", "electricity", "broadband"]),
        (.travel, ["travel", "hotel", "flights"]),
    ]

    /// Words that look like a store name after "on/at/from" but are not one.
    private static let notAStore: Set<String> = [
        "average", "total", "all", "everything", "it", "me", "my", "this", "that", "the", "a", "an",
        "food", "groceries", "shopping", "travel", "health",
    ]

    /// First words of store names too common to identify a store on their own.
    private static let genericFirstWords: Set<String> = [
        "fresh", "city", "metro", "super", "star", "new", "royal", "the", "grand", "good", "best",
    ]

    /// - Parameter merchants: store names from the person's own receipts, so
    ///   "how much on Swiggy" works for any store they have actually used.
    public func parse(_ question: String, now: Date, merchants: [String] = []) -> SpendingQuery {
        let text = question.lowercased()
        var query = SpendingQuery()

        if text.contains("how many") || text.contains("number of") {
            query.metric = .count
        } else if text.contains("average") {
            query.metric = .average
        }

        for (category, words) in Self.categoryWords where words.contains(where: { text.contains($0) }) {
            query.category = category
            break
        }

        query.interval = interval(in: text, now: now)
        query.merchant = merchant(in: text, known: merchants, hasCategory: query.category != nil)
        return query
    }

    // MARK: - Merchant

    private func merchant(in text: String, known: [String], hasCategory: Bool) -> String? {
        // 1. A store the person has actually used: full name first, then its first word.
        let names = Array(Set(known)).sorted { $0.count > $1.count }
        for name in names where text.contains(name.lowercased()) { return name }
        for name in names {
            guard let first = name.lowercased().split(separator: " ").first.map(String.init),
                  first.count >= 4, !Self.genericFirstWords.contains(first),
                  Self.containsWord(text, first) else { continue }
            return name
        }

        // 2. A brand Tally recognises, even with no receipts from it yet.
        if let brand = KnownMerchants.detect(in: text) { return brand.name }

        // 3. "on X", "at X", "from X".
        guard !hasCategory,
              let match = text.firstMatch(of: /\b(?:at|on|from) ([a-z0-9'&. ]+?)(?= in | on | last | this | for | during | by |\?|$)/)
        else { return nil }
        let candidate = String(match.1).trimmingCharacters(in: .whitespacesAndNewlines)
        let timeWords = ["month", "week", "year", "today", "yesterday"] + Self.months
        guard !candidate.isEmpty,
              !Self.notAStore.contains(candidate),
              !timeWords.contains(where: { candidate.contains($0) }) else { return nil }
        return candidate
    }

    private static func containsWord(_ text: String, _ word: String) -> Bool {
        let pattern = "\\b" + NSRegularExpression.escapedPattern(for: word) + "\\b"
        return text.range(of: pattern, options: .regularExpression) != nil
    }

    // MARK: - Dates

    private func interval(in text: String, now: Date) -> DateInterval? {
        if text.contains("today") { return calendar.dateInterval(of: .day, for: now) }
        if text.contains("yesterday"), let d = calendar.date(byAdding: .day, value: -1, to: now) {
            return calendar.dateInterval(of: .day, for: d)
        }
        if text.contains("this week") { return calendar.dateInterval(of: .weekOfYear, for: now) }
        if text.contains("last week"), let d = calendar.date(byAdding: .weekOfYear, value: -1, to: now) {
            return calendar.dateInterval(of: .weekOfYear, for: d)
        }
        if text.contains("this month") { return calendar.dateInterval(of: .month, for: now) }
        if text.contains("last month"), let d = calendar.date(byAdding: .month, value: -1, to: now) {
            return calendar.dateInterval(of: .month, for: d)
        }
        if text.contains("this year") { return calendar.dateInterval(of: .year, for: now) }

        for (index, name) in Self.months.enumerated() where text.contains(name) {
            let nowParts = calendar.dateComponents([.year, .month], from: now)
            var year = nowParts.year ?? 2026
            // A month later than the current one can only mean last year.
            if index + 1 > (nowParts.month ?? 12) { year -= 1 }
            guard let start = calendar.date(from: DateComponents(year: year, month: index + 1, day: 1)) else {
                return nil
            }
            return calendar.dateInterval(of: .month, for: start)
        }
        return nil
    }
}

extension SpendingQuery {
    /// How the question was understood, shown to the person so a wrong guess is obvious.
    public var summary: String {
        var parts: [String]
        switch metric {
        case .total: parts = ["Total spent"]
        case .count: parts = ["Number of receipts"]
        case .average: parts = ["Average per receipt"]
        }
        if let category { parts.append(category.title) }
        if let merchant { parts.append(merchant == merchant.lowercased() ? merchant.capitalized : merchant) }
        parts.append(interval.map(Self.describe) ?? "All time")
        return parts.joined(separator: " · ")
    }

    private static func describe(_ interval: DateInterval) -> String {
        let days = interval.duration / 86_400
        if days <= 1.5 { return interval.start.formatted(.dateTime.day().month(.abbreviated).year()) }
        if days <= 32 && days >= 27 { return interval.start.formatted(.dateTime.month(.wide).year()) }
        if days >= 360 { return interval.start.formatted(.dateTime.year()) }
        let end = interval.end.addingTimeInterval(-1)
        return "\(interval.start.formatted(.dateTime.day().month(.abbreviated))) – \(end.formatted(.dateTime.day().month(.abbreviated)))"
    }
}
