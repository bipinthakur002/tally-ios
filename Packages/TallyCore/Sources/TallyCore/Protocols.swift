import Foundation

/// Where receipts are stored. The domain only knows this protocol; the app supplies SwiftData.
@MainActor
public protocol ReceiptRepository {
    func all() throws -> [Receipt]
    func add(_ receipts: [Receipt]) throws
    func delete(ids: Set<UUID>) throws
}

/// Turns an image into text. The app supplies Vision.
public protocol TextRecognizing: Sendable {
    func text(in imageData: Data) async throws -> String
}

/// Tells the outside world (the widget) what the totals are now.
@MainActor
public protocol SnapshotPublishing {
    func publish(_ snapshot: SpendingSnapshot)
}
