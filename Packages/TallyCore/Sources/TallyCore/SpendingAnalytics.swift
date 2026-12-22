import Foundation

/// A structured question about spending, e.g. "how much on coffee in November".
public struct SpendingQuery: Equatable, Sendable {
    public enum Metric: Sendable { case total, count, average }

    public var metric: Metric
    public var category: SpendingCategory?
    public var merchant: String?
    public var interval: DateInterval?

    public init(metric: Metric = .total, category: SpendingCategory? = nil,
                merchant: String? = nil, interval: DateInterval? = nil) {
        self.metric = metric
        self.category = category
        self.merchant = merchant
        self.interval = interval
    }
}

public struct SpendingAnswer: Equatable, Sendable {
    public var amount: Decimal
    public var count: Int
    public var matching: [UUID]
}

public enum SpendingAnalytics {
    public static func evaluate(_ query: SpendingQuery, over receipts: [Receipt]) -> SpendingAnswer {
        let matches = receipts.filter { receipt in
            if let category = query.category, receipt.category != category { return false }
            if let merchant = query.merchant,
               !receipt.merchant.localizedCaseInsensitiveContains(merchant) { return false }
            if let interval = query.interval,
               !(receipt.date >= interval.start && receipt.date < interval.end) { return false }
            return true
        }
        let sum = matches.reduce(Decimal(0)) { $0 + $1.total }
        let amount: Decimal
        switch query.metric {
        case .total: amount = sum
        case .count: amount = Decimal(matches.count)
        case .average: amount = matches.isEmpty ? 0 : sum / Decimal(matches.count)
        }
        return SpendingAnswer(amount: amount, count: matches.count, matching: matches.map(\.id))
    }

    public static func totalsByCategory(_ receipts: [Receipt]) -> [(SpendingCategory, Decimal)] {
        Dictionary(grouping: receipts, by: \.category)
            .map { ($0.key, $0.value.reduce(Decimal(0)) { $0 + $1.total }) }
            .sorted { $0.1 > $1.1 }
    }

    /// Month start date (in `calendar`) mapped to the total spent that month, oldest first.
    public static func monthlyTotals(_ receipts: [Receipt], calendar: Calendar = .current) -> [(Date, Decimal)] {
        let grouped = Dictionary(grouping: receipts) {
            calendar.dateInterval(of: .month, for: $0.date)?.start ?? $0.date
        }
        return grouped
            .map { ($0.key, $0.value.reduce(Decimal(0)) { $0 + $1.total }) }
            .sorted { $0.0 < $1.0 }
    }
}
