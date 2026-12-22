import Foundation
import SwiftData
import TallyCore

/// SwiftData model. The pure `Receipt` value type lives in TallyCore so the
/// domain logic never depends on persistence.
@Model
final class StoredReceipt {
    var id: UUID = UUID()
    var merchant: String = ""
    var date: Date = Date()
    var total: Decimal = 0
    var tax: Decimal = 0
    var categoryRaw: String = SpendingCategory.other.rawValue
    var itemsData: Data = Data()

    init(_ receipt: Receipt) {
        id = receipt.id
        merchant = receipt.merchant
        date = receipt.date
        total = receipt.total
        tax = receipt.tax
        categoryRaw = receipt.category.rawValue
        itemsData = (try? JSONEncoder().encode(receipt.items)) ?? Data()
    }

    var receipt: Receipt {
        Receipt(
            id: id, merchant: merchant, date: date,
            items: (try? JSONDecoder().decode([LineItem].self, from: itemsData)) ?? [],
            tax: tax, total: total,
            category: SpendingCategory(rawValue: categoryRaw) ?? .other
        )
    }
}
