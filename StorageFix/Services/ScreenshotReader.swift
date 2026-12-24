import Foundation
import ImageIO
import StorageFixCore
import Vision

/// On-device text recognition. The image and its text are never stored.
enum ScreenshotReader {
    static func read(_ data: Data) async throws -> ParsedScreenshot {
        try await Task.detached(priority: .userInitiated) {
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.recognitionLanguages = ["en-US"]
            request.usesLanguageCorrection = false
            try VNImageRequestHandler(data: data).perform([request])
            let boxes: [TextBox] = (request.results ?? []).compactMap { observation in
                guard let best = observation.topCandidates(1).first else { return nil }
                let box = observation.boundingBox
                return TextBox(text: best.string, confidence: Double(best.confidence),
                               minX: box.minX, midY: box.midY, height: box.height)
            }
            return ScreenshotParser.parse(RowAssembler.lines(from: boxes))
        }.value
    }

    /// Capture time from the image metadata, when the file carries it.
    static func captureDate(_ data: Data) -> Date? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let exif = properties[kCGImagePropertyExifDictionary] as? [CFString: Any],
              let text = exif[kCGImagePropertyExifDateTimeOriginal] as? String else { return nil }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy:MM:dd HH:mm:ss"
        return formatter.date(from: text)
    }
}
