import Foundation
import Testing
@testable import TallyCore

// Test doubles for the protocols the app implements with SwiftData, Vision and WidgetKit.

@MainActor
final class InMemoryRepository: ReceiptRepository {
    enum Failure: Error { case simulated }
    var stored: [Receipt] = []
    var failOnAdd = false

    func all() throws -> [Receipt] { stored }
    func add(_ receipts: [Receipt]) throws {
        if failOnAdd { throw Failure.simulated }
        stored += receipts
    }
    func delete(ids: Set<UUID>) throws { stored.removeAll { ids.contains($0.id) } }
}

@MainActor
final class RecordingPublisher: SnapshotPublishing {
    var snapshots: [SpendingSnapshot] = []
    func publish(_ snapshot: SpendingSnapshot) { snapshots.append(snapshot) }
}

struct FakeRecognizer: TextRecognizing {
    let output: String
    func text(in imageData: Data) async throws -> String { output }
}

private var utc: Calendar {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(secondsFromGMT: 0)!
    return c
}

private func day(_ y: Int, _ m: Int, _ d: Int) -> Date {
    utc.date(from: DateComponents(year: y, month: m, day: d))!
}

@MainActor
struct LibraryTests {
    @Test func loadsNewestFirstAndPublishesASnapshot() {
        let repo = InMemoryRepository()
        repo.stored = [
            Receipt(merchant: "Old", date: day(2026, 1, 5), total: 10, category: .other),
            Receipt(merchant: "New", date: day(2026, 12, 5), total: 20, category: .other),
        ]
        let publisher = RecordingPublisher()
        let library = ReceiptLibrary(repository: repo, publisher: publisher, currencyCode: "INR", calendar: utc)
        #expect(library.receipts.map(\.merchant) == ["New", "Old"])
        #expect(publisher.snapshots.count == 1)
        #expect(publisher.snapshots[0].currencyCode == "INR")
    }

    @Test func addAndDeleteReloadAndRepublish() {
        let repo = InMemoryRepository()
        let publisher = RecordingPublisher()
        let library = ReceiptLibrary(repository: repo, publisher: publisher, calendar: utc)
        let receipt = Receipt(merchant: "Swiggy", date: .now, total: 357, category: .dining)

        library.add([receipt])
        #expect(library.receipts.count == 1)
        library.delete(ids: [receipt.id])
        #expect(library.receipts.isEmpty)
        #expect(publisher.snapshots.count == 3)   // init, add, delete
    }

    @Test func aFailedSaveReportsAnErrorAndKeepsExistingData() {
        let repo = InMemoryRepository()
        repo.stored = [Receipt(merchant: "Kept", date: .now, total: 5, category: .other)]
        let library = ReceiptLibrary(repository: repo, calendar: utc)
        repo.failOnAdd = true
        library.add([Receipt(merchant: "Lost", date: .now, total: 9, category: .other)])
        #expect(library.errorMessage != nil)
        #expect(library.receipts.map(\.merchant) == ["Kept"])
    }

    @Test func deleteAllEmptiesTheLibrary() {
        let repo = InMemoryRepository()
        repo.stored = [Receipt(merchant: "A", date: .now, total: 1, category: .other),
                       Receipt(merchant: "B", date: .now, total: 2, category: .other)]
        let library = ReceiptLibrary(repository: repo, calendar: utc)
        library.deleteAll()
        #expect(library.receipts.isEmpty)
    }
}

struct ScanReceiptTests {
    @Test func readsTheImageThenExtracts() async throws {
        let scan = ScanReceipt(recognizer: FakeRecognizer(output: "Zepto\nMilk 1L ₹68\nBread ₹45\nHandling Charge ₹4\nGrand Total ₹117"),
                               extractor: RuleBasedExtractor())
        let result = try await scan.fromImage(Data())
        #expect(result.merchant == "Zepto")
        #expect(result.total == 117)
        #expect(result.source == .rules)
    }

    @Test func extractsFromPastedTextWithoutTheRecognizer() async throws {
        let scan = ScanReceipt(recognizer: FakeRecognizer(output: "unused"), extractor: RuleBasedExtractor())
        let result = try await scan.fromText("Blue Door Coffee\nFlat White 4.50\nTOTAL 4.50")
        #expect(result.total == Decimal(string: "4.50"))
    }
}

struct AskSpendingTests {
    @Test func answersAndReturnsTheMatchingReceiptsNewestFirst() {
        let receipts = [
            Receipt(merchant: "Swiggy", date: day(2026, 12, 3), total: 300, category: .dining),
            Receipt(merchant: "Swiggy", date: day(2026, 12, 9), total: 200, category: .dining),
            Receipt(merchant: "Fresh Mart", date: day(2026, 12, 4), total: 50, category: .groceries),
        ]
        let result = AskSpending(calendar: utc)("how much on swiggy this month", over: receipts, now: day(2026, 12, 22))
        #expect(result.answer.amount == 500)
        #expect(result.receipts.map(\.total) == [200, 300])
    }

    @Test func noMatchesGivesAnEmptyAnswer() {
        let result = AskSpending(calendar: utc)("how much on zomato", over: [], now: day(2026, 12, 22))
        #expect(result.answer.count == 0)
        #expect(result.receipts.isEmpty)
    }
}

struct InsightsTests {
    @Test func comparesThisMonthWithLast() {
        let receipts = [
            Receipt(merchant: "A", date: day(2026, 12, 3), total: 50, category: .groceries),
            Receipt(merchant: "B", date: day(2026, 11, 3), total: 100, category: .dining),
        ]
        let insights = SpendingInsights.make(from: receipts, now: day(2026, 12, 22), calendar: utc)
        #expect(insights.thisMonth == 50)
        #expect(insights.lastMonth == 100)
        #expect(insights.changeFromLastMonth == -0.5)
        #expect(insights.byCategory.first?.category == .dining)
        #expect(insights.byMonth.count == 2)
    }

    @Test func noPreviousMonthMeansNoComparison() {
        let insights = SpendingInsights.make(from: [], now: day(2026, 12, 22), calendar: utc)
        #expect(insights.isEmpty)
        #expect(insights.changeFromLastMonth == nil)
    }
}

struct ReceiptMathTests {
    @Test func unexplainedAmountIsTheGapBetweenTotalAndItemsPlusTax() {
        let receipt = Receipt(
            merchant: "Swiggy", date: .now,
            items: [LineItem(name: "A", price: 250), LineItem(name: "B", price: 100)],
            tax: 2, total: 357, category: .dining
        )
        #expect(receipt.unexplainedAmount == 5)
    }
}
