import UIKit
import Vision

/// Reads text from a receipt photo with Vision, on device.
enum TextRecognizer {
    static func text(in image: UIImage) async throws -> String {
        guard let cgImage = image.cgImage else { return "" }
        let orientation = visionOrientation(image.imageOrientation)
        return try await Task.detached(priority: .userInitiated) {
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            let handler = VNImageRequestHandler(cgImage: cgImage, orientation: orientation)
            try handler.perform([request])
            return rows(from: request.results ?? [])
        }.value
    }

    private static func visionOrientation(_ o: UIImage.Orientation) -> CGImagePropertyOrientation {
        switch o {
        case .up: .up
        case .upMirrored: .upMirrored
        case .down: .down
        case .downMirrored: .downMirrored
        case .left: .left
        case .leftMirrored: .leftMirrored
        case .right: .right
        case .rightMirrored: .rightMirrored
        @unknown default: .up
        }
    }

    /// Vision returns word groups. Receipts put the price far from the item name, so
    /// observations on the same visual row are joined: "Latte" ... "4.50" becomes one line.
    static func rows(from observations: [VNRecognizedTextObservation]) -> String {
        let pieces = observations.compactMap { o -> (box: CGRect, text: String)? in
            guard let text = o.topCandidates(1).first?.string else { return nil }
            return (o.boundingBox, text)
        }.sorted { $0.box.midY > $1.box.midY }

        var rows: [[(box: CGRect, text: String)]] = []
        for piece in pieces {
            if let anchor = rows.last?.first, abs(anchor.box.midY - piece.box.midY) < 0.012 {
                rows[rows.count - 1].append(piece)
            } else {
                rows.append([piece])
            }
        }
        return rows
            .map { $0.sorted { $0.box.minX < $1.box.minX }.map(\.text).joined(separator: "   ") }
            .joined(separator: "\n")
    }
}
