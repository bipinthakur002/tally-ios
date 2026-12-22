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
        (.transport, ["transport", "uber", "taxi", "fuel", "petrol"]),
        (.health, ["health", "pharmacy", "medical"]),
        (.shopping, ["shopping", "clothes"]),
        (.entertainment, ["entertainment", "movies", "cinema"]),
        (.utilities, ["utilities", "electricity", "broadband"]),
        (.travel, ["travel", "hotel", "flights"]),
    ]

    public func parse(_ question: String, now: Date) -> SpendingQuery {
        let text = question.lowercased()
        var query = SpendingQuery()

        if text.contains("how many") || text.contains("number of") {
            query.metric = .count
        } else if text.contains("average") || text.contains("on average") {
            query.metric = .average
        }

        for (category, words) in Self.categoryWords where words.contains(where: { text.contains($0) }) {
            query.category = category
            break
        }

        query.interval = interval(in: text, now: now)

        if query.category == nil,
           let match = text.firstMatch(of: /\bat ([a-z0-9' &]+?)(?= in | on | last | this | for |\?|$)/) {
            let name = String(match.1).trimmingCharacters(in: .whitespaces)
            if !name.isEmpty { query.merchant = name }
        }
        return query
    }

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
