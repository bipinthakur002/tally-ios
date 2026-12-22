import Foundation
import Testing
@testable import TallyCore

struct AnalyticsTests {
    var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(secondsFromGMT: 0)!
        return c
    }

    func day(_ y: Int, _ m: Int, _ d: Int) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d))!
    }

    func sample() -> [Receipt] {
        [
            Receipt(merchant: "Blue Door Coffee", date: day(2026, 11, 3), total: 4, category: .coffee),
            Receipt(merchant: "Blue Door Coffee", date: day(2026, 11, 20), total: 6, category: .coffee),
            Receipt(merchant: "Fresh Mart", date: day(2026, 11, 8), total: 90, category: .groceries),
            Receipt(merchant: "Blue Door Coffee", date: day(2026, 12, 2), total: 5, category: .coffee),
        ]
    }

    @Test func parsesCoffeeInNovember() {
        let parser = RuleBasedQueryParser(calendar: calendar)
        let q = parser.parse("How much did I spend on coffee in November?", now: day(2026, 12, 22))
        let answer = SpendingAnalytics.evaluate(q, over: sample())
        #expect(q.category == .coffee)
        #expect(answer.amount == 10)
        #expect(answer.count == 2)
    }

    @Test func monthLaterThanNowMeansLastYear() {
        let parser = RuleBasedQueryParser(calendar: calendar)
        let q = parser.parse("spend in december", now: day(2026, 3, 1))
        #expect(calendar.component(.year, from: q.interval!.start) == 2025)
    }

    @Test func countsAndAverages() {
        let parser = RuleBasedQueryParser(calendar: calendar)
        let count = parser.parse("how many coffee receipts", now: day(2026, 12, 22))
        #expect(SpendingAnalytics.evaluate(count, over: sample()).amount == 3)
        let avg = parser.parse("average coffee spend", now: day(2026, 12, 22))
        #expect(SpendingAnalytics.evaluate(avg, over: sample()).amount == 5)
    }

    @Test func merchantQuery() {
        let parser = RuleBasedQueryParser(calendar: calendar)
        let q = parser.parse("how much did I spend at fresh mart", now: day(2026, 12, 22))
        #expect(q.merchant == "fresh mart")
        #expect(SpendingAnalytics.evaluate(q, over: sample()).amount == 90)
    }

    @Test func groupsByCategoryAndMonth() {
        let byCategory = SpendingAnalytics.totalsByCategory(sample())
        #expect(byCategory.first?.0 == .groceries)
        let monthly = SpendingAnalytics.monthlyTotals(sample(), calendar: calendar)
        #expect(monthly.count == 2)
        #expect(monthly[0].1 == 100)
    }
}
