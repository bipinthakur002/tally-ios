import Foundation
import Testing
@testable import TallyCore

struct SnapshotTests {
    var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(secondsFromGMT: 0)!
        return c
    }

    func day(_ y: Int, _ m: Int, _ d: Int) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d))!
    }

    @Test func summarisesThisAndLastMonth() {
        let receipts = [
            Receipt(merchant: "A", date: day(2026, 12, 3), total: 40, category: .groceries),
            Receipt(merchant: "B", date: day(2026, 12, 9), total: 10, category: .coffee),
            Receipt(merchant: "C", date: day(2026, 11, 20), total: 25, category: .dining),
        ]
        let s = SpendingSnapshot.make(from: receipts, now: day(2026, 12, 22), calendar: calendar, currencyCode: "INR")
        #expect(s.monthTotal == 50)
        #expect(s.lastMonthTotal == 25)
        #expect(s.topCategory == .groceries)
        #expect(s.receiptCount == 2)
    }

    @Test func emptyDataIsSafe() {
        let s = SpendingSnapshot.make(from: [], now: day(2026, 12, 22), calendar: calendar, currencyCode: "USD")
        #expect(s.monthTotal == 0)
        #expect(s.topCategory == nil)
    }

    @Test func roundTripsThroughJSON() throws {
        let s = SpendingSnapshot.make(from: [], now: day(2026, 12, 22), calendar: calendar, currencyCode: "USD")
        let data = try JSONEncoder().encode(s)
        #expect(try JSONDecoder().decode(SpendingSnapshot.self, from: data) == s)
    }
}
