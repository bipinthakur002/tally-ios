import Foundation

public struct KnownMerchant: Sendable, Equatable {
    public let name: String
    public let category: SpendingCategory
    public let keywords: [String]

    public init(name: String, category: SpendingCategory, keywords: [String]) {
        self.name = name
        self.category = category
        self.keywords = keywords
    }
}

/// Brands recognised anywhere in a receipt or screenshot. Food delivery is dining,
/// quick-commerce is groceries.
public enum KnownMerchants {
    public static let all: [KnownMerchant] = [
        // Food delivery and restaurants
        KnownMerchant(name: "Swiggy Instamart", category: .groceries, keywords: ["swiggy instamart", "instamart"]),
        KnownMerchant(name: "Swiggy", category: .dining, keywords: ["swiggy"]),
        KnownMerchant(name: "Zomato", category: .dining, keywords: ["zomato"]),
        KnownMerchant(name: "EatSure", category: .dining, keywords: ["eatsure"]),
        KnownMerchant(name: "McDonald's", category: .dining, keywords: ["mcdonald", "mcdonalds"]),
        KnownMerchant(name: "KFC", category: .dining, keywords: ["kfc"]),
        KnownMerchant(name: "Domino's", category: .dining, keywords: ["domino", "dominos"]),
        KnownMerchant(name: "Pizza Hut", category: .dining, keywords: ["pizza hut"]),
        KnownMerchant(name: "Burger King", category: .dining, keywords: ["burger king"]),
        // Coffee
        KnownMerchant(name: "Starbucks", category: .coffee, keywords: ["starbucks"]),
        KnownMerchant(name: "Cafe Coffee Day", category: .coffee, keywords: ["cafe coffee day", "ccd"]),
        KnownMerchant(name: "Third Wave Coffee", category: .coffee, keywords: ["third wave coffee"]),
        // Groceries and quick commerce
        KnownMerchant(name: "Blinkit", category: .groceries, keywords: ["blinkit", "grofers"]),
        KnownMerchant(name: "Zepto", category: .groceries, keywords: ["zepto"]),
        KnownMerchant(name: "BigBasket", category: .groceries, keywords: ["bigbasket", "big basket"]),
        KnownMerchant(name: "DMart", category: .groceries, keywords: ["dmart", "d-mart", "avenue supermarts"]),
        KnownMerchant(name: "JioMart", category: .groceries, keywords: ["jiomart"]),
        KnownMerchant(name: "Reliance Fresh", category: .groceries, keywords: ["reliance fresh"]),
        // Transport
        KnownMerchant(name: "Uber", category: .transport, keywords: ["uber"]),
        KnownMerchant(name: "Ola", category: .transport, keywords: ["ola cabs", "ola"]),
        KnownMerchant(name: "Rapido", category: .transport, keywords: ["rapido"]),
        KnownMerchant(name: "Namma Yatri", category: .transport, keywords: ["namma yatri"]),
        // Travel
        KnownMerchant(name: "IRCTC", category: .travel, keywords: ["irctc"]),
        KnownMerchant(name: "MakeMyTrip", category: .travel, keywords: ["makemytrip", "make my trip"]),
        KnownMerchant(name: "Cleartrip", category: .travel, keywords: ["cleartrip"]),
        KnownMerchant(name: "IndiGo", category: .travel, keywords: ["indigo"]),
        // Shopping
        KnownMerchant(name: "Amazon", category: .shopping, keywords: ["amazon"]),
        KnownMerchant(name: "Flipkart", category: .shopping, keywords: ["flipkart"]),
        KnownMerchant(name: "Myntra", category: .shopping, keywords: ["myntra"]),
        KnownMerchant(name: "Ajio", category: .shopping, keywords: ["ajio"]),
        KnownMerchant(name: "Nykaa", category: .shopping, keywords: ["nykaa"]),
        KnownMerchant(name: "Decathlon", category: .shopping, keywords: ["decathlon"]),
        KnownMerchant(name: "IKEA", category: .shopping, keywords: ["ikea"]),
        // Entertainment
        KnownMerchant(name: "BookMyShow", category: .entertainment, keywords: ["bookmyshow", "book my show"]),
        KnownMerchant(name: "Netflix", category: .entertainment, keywords: ["netflix"]),
        KnownMerchant(name: "Spotify", category: .entertainment, keywords: ["spotify"]),
        // Health
        KnownMerchant(name: "Apollo Pharmacy", category: .health, keywords: ["apollo pharmacy", "apollo"]),
        KnownMerchant(name: "PharmEasy", category: .health, keywords: ["pharmeasy"]),
        KnownMerchant(name: "Tata 1mg", category: .health, keywords: ["1mg", "tata 1mg"]),
        KnownMerchant(name: "Practo", category: .health, keywords: ["practo"]),
        // Utilities
        KnownMerchant(name: "Jio", category: .utilities, keywords: ["reliance jio", "jio recharge", "jiofiber"]),
        KnownMerchant(name: "Airtel", category: .utilities, keywords: ["airtel"]),
    ]

    /// The brand that appears earliest in the text (longest name wins a tie, so
    /// "Swiggy Instamart" beats "Swiggy"). Whole words only.
    public static func detect(in text: String) -> KnownMerchant? {
        let lower = text.lowercased()
        var best: (merchant: KnownMerchant, start: String.Index, length: Int)?
        for merchant in all {
            for keyword in merchant.keywords {
                let pattern = "\\b" + NSRegularExpression.escapedPattern(for: keyword) + "\\b"
                guard let range = lower.range(of: pattern, options: .regularExpression) else { continue }
                if let current = best {
                    let earlier = range.lowerBound < current.start
                    let sameButLonger = range.lowerBound == current.start && keyword.count > current.length
                    if !(earlier || sameButLonger) { continue }
                }
                best = (merchant, range.lowerBound, keyword.count)
            }
        }
        return best?.merchant
    }
}
