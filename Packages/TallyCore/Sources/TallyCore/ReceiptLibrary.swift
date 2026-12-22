import Foundation
import Observation

/// The single source of truth for receipts while the app runs. Screens read `receipts`;
/// changes go through here, so storage and the widget always see the same data.
@MainActor
@Observable
public final class ReceiptLibrary {
    /// Newest first.
    public private(set) var receipts: [Receipt] = []
    public private(set) var errorMessage: String?

    @ObservationIgnored private let repository: ReceiptRepository
    @ObservationIgnored private let publisher: SnapshotPublishing?
    @ObservationIgnored private let currencyCode: String
    @ObservationIgnored private let calendar: Calendar

    public init(repository: ReceiptRepository, publisher: SnapshotPublishing? = nil,
                currencyCode: String = "USD", calendar: Calendar = .current) {
        self.repository = repository
        self.publisher = publisher
        self.currencyCode = currencyCode
        self.calendar = calendar
        reload()
    }

    public func reload() {
        do {
            receipts = try repository.all().sorted { $0.date > $1.date }
        } catch {
            errorMessage = "Couldn't load your receipts."
        }
        publisher?.publish(SpendingSnapshot.make(from: receipts, calendar: calendar, currencyCode: currencyCode))
    }

    public func add(_ new: [Receipt]) {
        perform("Couldn't save the receipt.") { try repository.add(new) }
    }

    public func delete(ids: Set<UUID>) {
        perform("Couldn't delete the receipt.") { try repository.delete(ids: ids) }
    }

    public func deleteAll() {
        delete(ids: Set(receipts.map(\.id)))
    }

    private func perform(_ failure: String, _ work: () throws -> Void) {
        do {
            try work()
            errorMessage = nil
        } catch {
            errorMessage = failure
        }
        reload()
    }
}
