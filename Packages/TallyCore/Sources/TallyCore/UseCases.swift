import Foundation

/// Image or text in, extracted receipt out.
public struct ScanReceipt: Sendable {
    private let recognizer: TextRecognizing
    private let extractor: ReceiptExtracting

    public init(recognizer: TextRecognizing, extractor: ReceiptExtracting) {
        self.recognizer = recognizer
        self.extractor = extractor
    }

    public func fromImage(_ imageData: Data) async throws -> ExtractedReceipt {
        try await fromText(recognizer.text(in: imageData))
    }

    public func fromText(_ text: String) async throws -> ExtractedReceipt {
        try await extractor.extract(from: text)
    }
}

/// Question in, answer plus the receipts behind it out.
public struct AskSpending: Sendable {
    public struct Result: Sendable {
        public let query: SpendingQuery
        public let answer: SpendingAnswer
        /// Newest first.
        public let receipts: [Receipt]
    }

    private let calendar: Calendar

    public init(calendar: Calendar = .current) {
        self.calendar = calendar
    }

    public func callAsFunction(_ question: String, over receipts: [Receipt], now: Date = .now) -> Result {
        let merchants = Array(Set(receipts.map(\.merchant)))
        let query = RuleBasedQueryParser(calendar: calendar).parse(question, now: now, merchants: merchants)
        let answer = SpendingAnalytics.evaluate(query, over: receipts)
        let matched = receipts.filter { answer.matching.contains($0.id) }.sorted { $0.date > $1.date }
        return Result(query: query, answer: answer, receipts: matched)
    }
}

/// Everything the Insights screen shows, computed once from the receipts.
public struct SpendingInsights: Equatable, Sendable {
    public struct CategoryTotal: Identifiable, Equatable, Sendable {
        public var id: SpendingCategory { category }
        public let category: SpendingCategory
        public let total: Decimal
    }

    public struct MonthTotal: Identifiable, Equatable, Sendable {
        public var id: Date { month }
        public let month: Date
        public let total: Decimal
    }

    public let thisMonth: Decimal
    public let lastMonth: Decimal
    public let byCategory: [CategoryTotal]
    public let byMonth: [MonthTotal]

    public var isEmpty: Bool { byMonth.isEmpty }

    /// Fractional change from last month, e.g. -0.17 for 17% less. Nil when there is nothing to compare.
    public var changeFromLastMonth: Double? {
        guard lastMonth > 0 else { return nil }
        return NSDecimalNumber(decimal: (thisMonth - lastMonth) / lastMonth).doubleValue
    }

    public static func make(from receipts: [Receipt], now: Date = .now, calendar: Calendar = .current) -> SpendingInsights {
        func spent(monthsAgo: Int) -> Decimal {
            guard let day = calendar.date(byAdding: .month, value: -monthsAgo, to: now),
                  let interval = calendar.dateInterval(of: .month, for: day) else { return 0 }
            return SpendingAnalytics.evaluate(SpendingQuery(interval: interval), over: receipts).amount
        }
        return SpendingInsights(
            thisMonth: spent(monthsAgo: 0),
            lastMonth: spent(monthsAgo: 1),
            byCategory: SpendingAnalytics.totalsByCategory(receipts).map { CategoryTotal(category: $0.0, total: $0.1) },
            byMonth: SpendingAnalytics.monthlyTotals(receipts, calendar: calendar).map { MonthTotal(month: $0.0, total: $0.1) }
        )
    }
}
