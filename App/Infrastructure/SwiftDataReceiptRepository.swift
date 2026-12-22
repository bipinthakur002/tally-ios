import Foundation
import SwiftData
import TallyCore

/// Stores receipts in SwiftData. The rest of the app only sees `ReceiptRepository`.
@MainActor
struct SwiftDataReceiptRepository: ReceiptRepository {
    let context: ModelContext

    func all() throws -> [Receipt] {
        try context.fetch(FetchDescriptor<StoredReceipt>()).map(\.receipt)
    }

    func add(_ receipts: [Receipt]) throws {
        receipts.forEach { context.insert(StoredReceipt($0)) }
        try context.save()
    }

    func delete(ids: Set<UUID>) throws {
        let doomed = try context.fetch(FetchDescriptor<StoredReceipt>()).filter { ids.contains($0.id) }
        doomed.forEach(context.delete)
        try context.save()
    }
}
