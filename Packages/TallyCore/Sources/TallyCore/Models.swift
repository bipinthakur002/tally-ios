import Foundation

public enum SpendingCategory: String, Codable, CaseIterable, Sendable {
    case groceries, dining, coffee, transport, health, shopping, entertainment, utilities, travel, other

    public var title: String { rawValue.capitalized }
}

public struct LineItem: Codable, Hashable, Sendable, Identifiable {
    public var id: UUID
    public var name: String
    public var quantity: Int
    public var price: Decimal

    public init(id: UUID = UUID(), name: String, quantity: Int = 1, price: Decimal) {
        self.id = id
        self.name = name
        self.quantity = quantity
        self.price = price
    }
}

/// What an extractor (rule based or on-device AI) returns from raw receipt text.
public struct ExtractedReceipt: Codable, Hashable, Sendable {
    public var merchant: String
    public var date: Date?
    public var items: [LineItem]
    public var tax: Decimal?
    public var total: Decimal?
    public var category: SpendingCategory
    /// 0...1. How much of the receipt could be understood and cross-checked.
    public var confidence: Double
    /// Which extractor produced this result.
    public var source: Source

    public enum Source: String, Codable, Sendable {
        case rules
        case onDeviceAI
    }

    public init(
        merchant: String,
        date: Date? = nil,
        items: [LineItem] = [],
        tax: Decimal? = nil,
        total: Decimal? = nil,
        category: SpendingCategory = .other,
        confidence: Double = 0,
        source: Source = .rules
    ) {
        self.merchant = merchant
        self.date = date
        self.items = items
        self.tax = tax
        self.total = total
        self.category = category
        self.confidence = confidence
        self.source = source
    }
}

/// A saved receipt. The app maps this to and from its persistence model.
public struct Receipt: Codable, Hashable, Sendable, Identifiable {
    public var id: UUID
    public var merchant: String
    public var date: Date
    public var items: [LineItem]
    public var tax: Decimal
    public var total: Decimal
    public var category: SpendingCategory

    public init(
        id: UUID = UUID(),
        merchant: String,
        date: Date,
        items: [LineItem] = [],
        tax: Decimal = 0,
        total: Decimal,
        category: SpendingCategory
    ) {
        self.id = id
        self.merchant = merchant
        self.date = date
        self.items = items
        self.tax = tax
        self.total = total
        self.category = category
    }

    /// Part of the total that the items and fees do not account for. Zero when everything adds up.
    public var unexplainedAmount: Decimal {
        total - items.reduce(0) { $0 + $1.price } - tax
    }
}

public protocol ReceiptExtracting: Sendable {
    func extract(from text: String) async throws -> ExtractedReceipt
}
