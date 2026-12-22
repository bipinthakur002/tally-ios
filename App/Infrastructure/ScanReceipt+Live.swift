import TallyCore
import UIKit

/// Vision OCR behind the engine's `TextRecognizing` protocol.
struct VisionTextRecognizer: TextRecognizing {
    func text(in imageData: Data) async throws -> String {
        guard let image = UIImage(data: imageData) else { return "" }
        return try await TextRecognizer.text(in: image)
    }
}

extension ScanReceipt {
    /// Production wiring: Vision for reading, rules plus on-device AI for understanding.
    static var live: ScanReceipt {
        ScanReceipt(recognizer: VisionTextRecognizer(), extractor: HybridExtractor())
    }
}
