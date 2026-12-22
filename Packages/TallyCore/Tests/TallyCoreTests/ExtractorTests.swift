import Foundation
import Testing
@testable import TallyCore

struct ExtractorTests {
    let cafe = """
    Blue Door Coffee Roasters
    12 Park Street
    2026-11-14 08:42
    Flat White          4.50
    2 x Croissant       7.00
    Subtotal           11.50
    GST 5%              0.58
    TOTAL              12.08
    VISA ****1234      12.08
    """

    @Test func extractsMerchantDateTotalAndItems() throws {
        let r = RuleBasedExtractor().parse(cafe)
        #expect(r.merchant == "Blue Door Coffee Roasters")
        #expect(r.total == Decimal(string: "12.08"))
        #expect(r.tax == Decimal(string: "0.58"))
        #expect(r.items.count == 2)
        #expect(r.items[1].quantity == 2)
        #expect(r.items[1].name == "Croissant")
        #expect(r.category == .coffee)
        #expect(r.date != nil)
    }

    @Test func confidenceIsFullWhenTotalsReconcile() {
        let r = RuleBasedExtractor().parse(cafe)
        #expect(abs(r.confidence - 1.0) < 0.0001)
    }

    @Test func confidenceDropsWhenTotalDoesNotReconcile() {
        let bad = cafe.replacingOccurrences(of: "TOTAL              12.08", with: "TOTAL              99.99")
        let r = RuleBasedExtractor().parse(bad)
        #expect(r.confidence < 1.0)
    }

    @Test func handlesThousandsSeparatorsAndRupeeSign() {
        let text = """
        Reliance Fresh Supermarket
        22/12/2026
        Basmati Rice 5kg   ₹1,250.00
        TOTAL              ₹1,250.00
        """
        let r = RuleBasedExtractor().parse(text)
        #expect(r.total == Decimal(string: "1250.00"))
        #expect(r.category == .groceries)
    }

    @Test func unknownTextDoesNotCrash() {
        let r = RuleBasedExtractor().parse("???")
        #expect(r.merchant == "Unknown merchant")
        #expect(r.confidence == 0)
    }
}
