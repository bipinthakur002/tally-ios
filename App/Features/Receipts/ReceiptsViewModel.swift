import Foundation
import Observation
import TallyCore

/// Scanning flow: image or text in, a draft to review out.
@MainActor
@Observable
final class ReceiptsViewModel {
    struct Draft: Identifiable {
        let id = UUID()
        let receipt: ExtractedReceipt
    }

    var draft: Draft?
    private(set) var isBusy = false
    private(set) var failure: String?

    private let scan: ScanReceipt

    init(scan: ScanReceipt = .live) {
        self.scan = scan
    }

    func read(imageData: Data) async {
        await run { try await self.scan.fromImage(imageData) }
    }

    func read(text: String) async {
        await run { try await self.scan.fromText(text) }
    }

    func dismissDraft() { draft = nil }
    func dismissFailure() { failure = nil }

    private func run(_ work: () async throws -> ExtractedReceipt) async {
        isBusy = true
        defer { isBusy = false }
        do {
            draft = Draft(receipt: try await work())
        } catch {
            failure = "Couldn't read that receipt. Try a clearer photo or paste the text."
        }
    }
}
