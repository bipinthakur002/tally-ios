import Foundation
import TallyCore
#if canImport(FoundationModels)
import FoundationModels
#endif

/// Rules first (instant, free, predictable). If the totals do not reconcile and Apple's
/// on-device model is available, ask it too and keep whichever result reconciles better.
struct HybridExtractor: ReceiptExtracting {
    func extract(from text: String) async throws -> ExtractedReceipt {
        let rules = try await RuleBasedExtractor().extract(from: text)
        #if canImport(FoundationModels)
        // Ask the on-device model when the totals don't reconcile, or when the rules
        // couldn't tell what kind of purchase this was.
        if rules.confidence < 1.0 || rules.category == .other,
           #available(iOS 26.0, macOS 26.0, *), OnDeviceExtractor.isAvailable,
           let ai = try? await OnDeviceExtractor().extract(from: text) {
            if ai.confidence > rules.confidence {
                var best = ai
                if best.category == .other, rules.category != .other { best.category = rules.category }
                return best
            }
            if rules.category == .other, ai.category != .other {
                var merged = rules
                merged.category = ai.category
                merged.source = .onDeviceAI
                return merged
            }
        }
        #endif
        return rules
    }
}

#if canImport(FoundationModels)
@available(iOS 26.0, macOS 26.0, *)
@Generable
struct GeneratedItem {
    @Guide(description: "Item name, without the price")
    var name: String
    @Guide(description: "Quantity bought, 1 if not shown")
    var quantity: Int
    @Guide(description: "Full amount charged for this line, quantity already included")
    var price: Double
}

@available(iOS 26.0, macOS 26.0, *)
@Generable
struct GeneratedReceipt {
    @Guide(description: "Name of the store or business")
    var merchant: String
    @Guide(description: "Purchase date as yyyy-MM-dd, or an empty string if it is not printed")
    var date: String
    var items: [GeneratedItem]
    @Guide(description: "Total tax as a plain number, 0 if none")
    var tax: Double
    @Guide(description: "Grand total paid, as a plain number")
    var total: Double
    @Guide(description: "Exactly one of: groceries, dining, coffee, transport, health, shopping, entertainment, utilities, travel, other")
    var category: String
}

/// Apple's on-device language model. No network, no API key, nothing leaves the phone.
@available(iOS 26.0, macOS 26.0, *)
struct OnDeviceExtractor: ReceiptExtracting {
    static var isAvailable: Bool {
        if case .available = SystemLanguageModel.default.availability { return true }
        return false
    }

    func extract(from text: String) async throws -> ExtractedReceipt {
        let session = LanguageModelSession(instructions: """
            You read OCR text from shop receipts and return structured data. \
            Copy numbers exactly as printed. Never invent items or amounts.
            """)
        let response = try await session.respond(
            to: "Receipt text:\n\(text)", generating: GeneratedReceipt.self
        )
        return Self.convert(response.content)
    }

    static func convert(_ g: GeneratedReceipt) -> ExtractedReceipt {
        func dec(_ d: Double) -> Decimal {
            Decimal(string: String(format: "%.2f", d), locale: Locale(identifier: "en_US_POSIX")) ?? 0
        }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd"

        let items = g.items.map { LineItem(name: $0.name, quantity: max($0.quantity, 1), price: dec($0.price)) }
        let date = formatter.date(from: g.date)
        let tax: Decimal? = g.tax > 0 ? dec(g.tax) : nil
        let total: Decimal? = g.total > 0 ? dec(g.total) : nil
        let merchant = g.merchant.isEmpty ? "Unknown merchant" : g.merchant
        return ExtractedReceipt(
            merchant: merchant, date: date, items: items, tax: tax, total: total,
            category: SpendingCategory(rawValue: g.category.lowercased()) ?? .other,
            confidence: ExtractedReceipt.score(merchant: merchant, date: date, items: items, tax: tax, total: total),
            source: .onDeviceAI
        )
    }
}
#endif
