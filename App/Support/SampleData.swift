import Foundation
import TallyCore

/// Made-up receipts so the app is explorable without scanning anything.
enum SampleData {
    private struct Shop {
        let name: String
        let category: SpendingCategory
        let items: [String]
        let range: ClosedRange<Int>   // total in whole currency units
    }

    private static let shops: [Shop] = [
        Shop(name: "Blue Door Coffee", category: .coffee, items: ["Flat White", "Croissant", "Cold Brew"], range: 3...9),
        Shop(name: "Fresh Mart", category: .groceries, items: ["Vegetables", "Milk", "Bread", "Eggs", "Rice"], range: 25...95),
        Shop(name: "Spice Route Kitchen", category: .dining, items: ["Paneer Tikka", "Biryani", "Naan"], range: 18...60),
        Shop(name: "Swiggy", category: .dining, items: ["Veg Biryani", "Paneer Tikka", "Garlic Naan"], range: 15...55),
        Shop(name: "Zomato", category: .dining, items: ["Butter Chicken", "Roti", "Lassi"], range: 14...48),
        Shop(name: "Metro Cab", category: .transport, items: ["Ride"], range: 6...22),
        Shop(name: "CityCare Pharmacy", category: .health, items: ["Vitamins", "Pain Relief"], range: 8...40),
        Shop(name: "Pageturner Books", category: .shopping, items: ["Paperback", "Notebook"], range: 12...45),
        Shop(name: "Starlight Cinema", category: .entertainment, items: ["Tickets", "Popcorn"], range: 10...28),
    ]

    /// Deterministic, so screenshots and tests are reproducible.
    static func receipts(endingAt now: Date = .now, days: Int = 150, calendar: Calendar = .current) -> [Receipt] {
        var state: UInt64 = 0x9E3779B97F4A7C15
        func next(_ upper: Int) -> Int {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return Int((state >> 33) % UInt64(upper))
        }
        var result: [Receipt] = []
        for offset in 0..<days {
            guard let day = calendar.date(byAdding: .day, value: -offset, to: now) else { continue }
            for _ in 0..<(next(3)) {   // 0, 1 or 2 receipts a day
                let shop = shops[next(shops.count)]
                let whole = shop.range.lowerBound + next(shop.range.count)
                let cents = next(100)
                let total = Decimal(whole) + Decimal(cents) / 100
                let count = min(shop.items.count, 1 + next(3))
                let names = Array(shop.items.shuffledDeterministically(seed: next(1000)).prefix(count))
                let each = (total / Decimal(count)).rounded(2)
                var items = names.map { LineItem(name: $0, price: each) }
                // Put any rounding remainder on the last line so lines add up exactly.
                let drift = total - each * Decimal(count)
                if let last = items.indices.last { items[last].price += drift }
                result.append(Receipt(merchant: shop.name, date: day, items: items, total: total, category: shop.category))
            }
        }
        return result
    }

    static let sampleReceiptText = """
    Blue Door Coffee Roasters
    12 Park Street
    2026-12-20 08:42
    Flat White          4.50
    2 x Croissant       7.00
    Subtotal           11.50
    GST 5%              0.58
    TOTAL              12.08
    VISA ****1234      12.08
    """
}

private extension Array {
    func shuffledDeterministically(seed: Int) -> [Element] {
        guard count > 1 else { return self }
        let shift = seed % count
        return Array(self[shift...] + self[..<shift])
    }
}

private extension Decimal {
    func rounded(_ scale: Int) -> Decimal {
        var value = self
        var result = Decimal()
        NSDecimalRound(&result, &value, scale, .plain)
        return result
    }
}
