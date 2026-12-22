import Foundation
import Testing
@testable import TallyCore

struct IndianReceiptTests {
    /// An app order summary: no decimals, fees, a coupon and a grand total.
    let swiggyOrder = """
    Swiggy
    Order #123456789
    Ordered on 20 Dec 2026, 8:45 PM
    1 x Paneer Tikka ₹250
    2 x Garlic Naan ₹100
    Item Total ₹350
    Delivery Partner Fee ₹30
    Platform Fee ₹5
    GST and Restaurant Charges ₹22
    Coupon: SAVE50 -₹50
    Grand Total ₹357
    You saved ₹50 on this order
    """

    @Test func readsAmountsWithoutDecimalsAndReconciles() {
        let r = RuleBasedExtractor().parse(swiggyOrder)
        #expect(r.merchant == "Swiggy")
        #expect(r.category == .dining)
        #expect(r.total == 357)
        #expect(r.items.count == 2)
        #expect(r.items[1].quantity == 2)
        #expect(r.items[1].price == 100)
        // 30 + 5 + 22 - 50
        #expect(r.tax == 7)
        #expect(r.date != nil)
        #expect(abs(r.confidence - 1.0) < 0.0001)
    }

    @Test func orderNumbersAndTimesAreNotItems() {
        let r = RuleBasedExtractor().parse(swiggyOrder)
        #expect(!r.items.contains { $0.name.lowercased().contains("order") })
    }

    @Test func savingsLineIsNotTheTotal() {
        let text = "Zomato\nPaneer Wrap ₹180\nTotal Savings ₹40\nBill Total ₹180"
        let r = RuleBasedExtractor().parse(text)
        #expect(r.total == 180)
    }

    @Test func foodDeliveryIsDetectedWithoutABrandName() {
        let text = """
        Green Leaf Kitchen
        1 x Veg Biryani ₹220
        Item Total ₹220
        Platform Fee ₹5
        Delivery Partner Fee ₹25
        To Pay ₹250
        """
        let r = RuleBasedExtractor().parse(text)
        #expect(r.merchant == "Green Leaf Kitchen")
        #expect(r.category == .dining)
        #expect(r.total == 250)
    }

    @Test func quickCommerceIsGroceries() {
        let text = "Zepto\nMilk 1L ₹68\nBread ₹45\nHandling Charge ₹4\nGrand Total ₹117"
        let r = RuleBasedExtractor().parse(text)
        #expect(r.merchant == "Zepto")
        #expect(r.category == .groceries)
        #expect(r.total == 117)
    }

    @Test func roundingOffStillReconciles() {
        let text = "Fresh Bakery\n2 x Croissant 7.00\nGST 0.40\nRound off -0.10\nTOTAL 7.30"
        let r = RuleBasedExtractor().parse(text)
        #expect(r.total == Decimal(string: "7.30"))
        #expect(r.confidence >= 0.8)
    }

    @Test func detectsBrandsAnywhereInTheText() {
        #expect(KnownMerchants.detect(in: "Thank you for riding with Rapido")?.name == "Rapido")
        #expect(KnownMerchants.detect(in: "Order from Swiggy Instamart")?.name == "Swiggy Instamart")
        #expect(KnownMerchants.detect(in: "Cardamom tea 40")?.name == nil)
        #expect(KnownMerchants.detect(in: "Zomato order delivered")?.category == .dining)
        #expect(KnownMerchants.detect(in: "Blinkit")?.category == .groceries)
    }

    @Test func wholeWordsOnly() {
        // "ola" must not match inside "Gola" or "Cola".
        #expect(KnownMerchants.detect(in: "Coca Cola bottle") == nil)
    }
}

struct MerchantQuestionTests {
    var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(secondsFromGMT: 0)!
        return c
    }

    func day(_ y: Int, _ m: Int, _ d: Int) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d))!
    }

    let known = ["Swiggy", "Blue Door Coffee", "Fresh Mart"]

    @Test func matchesAStoreFromTheUsersReceipts() {
        let parser = RuleBasedQueryParser(calendar: calendar)
        let q = parser.parse("How much did I spend on swiggy last month?", now: day(2026, 12, 22), merchants: known)
        #expect(q.merchant == "Swiggy")
        #expect(q.interval != nil)
    }

    @Test func matchesByFirstWordOfAStoreName() {
        let parser = RuleBasedQueryParser(calendar: calendar)
        let q = parser.parse("spend from blue door in november", now: day(2026, 12, 22), merchants: known)
        #expect(q.merchant == "Blue Door Coffee")
    }

    @Test func recognisesABrandWithNoReceiptsYet() {
        let parser = RuleBasedQueryParser(calendar: calendar)
        let q = parser.parse("how much on zomato this month", now: day(2026, 12, 22), merchants: known)
        #expect(q.merchant == "Zomato")
        let answer = SpendingAnalytics.evaluate(q, over: [])
        #expect(answer.count == 0)
    }

    @Test func fromAndOnPhrasesWorkForUnknownStores() {
        let parser = RuleBasedQueryParser(calendar: calendar)
        #expect(parser.parse("spend from corner shop", now: .now).merchant == "corner shop")
        #expect(parser.parse("how much did I spend on average", now: .now).merchant == nil)
    }

    @Test func summaryExplainsTheQuestion() {
        let parser = RuleBasedQueryParser(calendar: calendar)
        let q = parser.parse("how many swiggy orders this month", now: day(2026, 12, 22), merchants: known)
        #expect(q.summary.contains("Number of receipts"))
        #expect(q.summary.contains("Swiggy"))
        #expect(q.summary.contains("2026"))
    }

    @Test func swiggyReceiptsAreFound() {
        let receipts = [
            Receipt(merchant: "Swiggy", date: day(2026, 12, 3), total: 357, category: .dining),
            Receipt(merchant: "Blue Door Coffee", date: day(2026, 12, 4), total: 5, category: .coffee),
        ]
        let parser = RuleBasedQueryParser(calendar: calendar)
        let q = parser.parse("spend on swiggy", now: day(2026, 12, 22), merchants: known)
        #expect(SpendingAnalytics.evaluate(q, over: receipts).amount == 357)
    }
}

struct OCRMisreadTests {
    /// Vision commonly reads "₹" as "7". Same order as the Swiggy test, as an OCR engine might return it.
    let misread = """
    Swiggy
    Ordered on 20 Dec 2026, 8:45 PM
    1 x Paneer Tikka 7250
    2 x Garlic Naan 7100
    Item Total 7350
    Delivery Partner Fee 730
    Platform Fee 75
    GST and Restaurant Charges 722
    Coupon: SAVE50 -750
    Grand Total 7,357
    """

    @Test func recoversFromRupeeSymbolReadAsSeven() {
        let r = RuleBasedExtractor().parse(misread)
        #expect(r.total == 357)
        #expect(r.items.count == 2)
        #expect(r.tax == 7)
        #expect(abs(r.confidence - 1.0) < 0.0001)
    }

    @Test func genuineSevenHundredAmountsAreLeftAlone() {
        let text = "Corner Hardware\n2026-12-20\nPaint 700.00\nBrush 75.00\nTOTAL 775.00"
        let r = RuleBasedExtractor().parse(text)
        #expect(r.total == 775)
        #expect(r.items.map(\.price) == [700, 75])
    }
}

struct RealOCRTests {
    /// What Vision actually returned for a rendered order image: the rupee sign read as
    /// "$", "2", "R" and "7" on different lines, and one fee amount dropped entirely.
    let vision = """
    9:41
    Order Summary
    Swiggy
    Order #123456789
    Ordered on 20 Dec 2026, 8:45 PM
    1 x Paneer Tikka   $250
    2 x Garlic Naan   2100
    Item Total   R350
    Delivery Partner Fee   730
    Platform Fee
    GST and Restaurant Charges   722
    Coupon: SAVE50   -750
    Grand Total   7357
    You saved 750 on this order
    """

    @Test func recoversTheOrderFromMixedMisreads() {
        let r = RuleBasedExtractor().parse(vision)
        #expect(r.merchant == "Swiggy")
        #expect(r.category == .dining)
        #expect(r.total == 357)
        #expect(r.items.map(\.price) == [250, 100])
        // The dropped platform fee leaves the total unexplained, so it must not claim full confidence.
        #expect(r.confidence < 1.0)
    }

    @Test func fullyReadableOrderStillReachesFullConfidence() {
        let r = RuleBasedExtractor().parse(vision.replacingOccurrences(of: "Platform Fee", with: "Platform Fee   75"))
        #expect(r.total == 357)
        #expect(abs(r.confidence - 1.0) < 0.0001)
    }
}
