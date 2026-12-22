import Foundation

/// A small summary the app writes for the home-screen widget to read.
/// The widget never touches the database, it only reads this.
public struct SpendingSnapshot: Codable, Equatable, Sendable {
    public var monthTotal: Decimal
    public var lastMonthTotal: Decimal
    public var topCategory: SpendingCategory?
    public var topCategoryTotal: Decimal
    public var receiptCount: Int
    public var updated: Date
    public var currencyCode: String

    public static let appGroup = "group.io.github.bipinthakur002.tally"
    private static let storageKey = "spendingSnapshot"

    public init(monthTotal: Decimal, lastMonthTotal: Decimal, topCategory: SpendingCategory?,
                topCategoryTotal: Decimal, receiptCount: Int, updated: Date, currencyCode: String) {
        self.monthTotal = monthTotal
        self.lastMonthTotal = lastMonthTotal
        self.topCategory = topCategory
        self.topCategoryTotal = topCategoryTotal
        self.receiptCount = receiptCount
        self.updated = updated
        self.currencyCode = currencyCode
    }

    public static func make(from receipts: [Receipt], now: Date = .now,
                            calendar: Calendar = .current, currencyCode: String) -> SpendingSnapshot {
        func month(offset: Int) -> [Receipt] {
            guard let day = calendar.date(byAdding: .month, value: offset, to: now),
                  let interval = calendar.dateInterval(of: .month, for: day) else { return [] }
            return receipts.filter { $0.date >= interval.start && $0.date < interval.end }
        }
        let current = month(offset: 0)
        let top = SpendingAnalytics.totalsByCategory(current).first
        return SpendingSnapshot(
            monthTotal: current.reduce(0) { $0 + $1.total },
            lastMonthTotal: month(offset: -1).reduce(0) { $0 + $1.total },
            topCategory: top?.0, topCategoryTotal: top?.1 ?? 0,
            receiptCount: current.count, updated: now, currencyCode: currencyCode
        )
    }

    // MARK: Shared storage (App Group, falls back to standard defaults if the group is unavailable)

    private static var defaults: UserDefaults { UserDefaults(suiteName: appGroup) ?? .standard }

    public func save() {
        guard let data = try? JSONEncoder().encode(self) else { return }
        Self.defaults.set(data, forKey: Self.storageKey)
    }

    public static func load() -> SpendingSnapshot? {
        guard let data = defaults.data(forKey: storageKey) else { return nil }
        return try? JSONDecoder().decode(SpendingSnapshot.self, from: data)
    }
}
