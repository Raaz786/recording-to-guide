import CoreGraphics
import Foundation
import Vision

/// Reads the text in a screenshot, on-device.
public enum ScreenTextReader {
    /// Text lines in the image, largest text first, without duplicates.
    public static func lines(in image: CGImage, minimumLength: Int = 3) throws -> [String] {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = false
        try VNImageRequestHandler(cgImage: image, options: [:]).perform([request])

        let observations = (request.results ?? []).sorted { $0.boundingBox.height > $1.boundingBox.height }
        var seen = Set<String>()
        var lines: [String] = []
        for observation in observations {
            guard let candidate = observation.topCandidates(1).first else { continue }
            let text = candidate.string.trimmingCharacters(in: .whitespacesAndNewlines)
            guard text.count >= minimumLength, seen.insert(text.lowercased()).inserted else { continue }
            lines.append(text)
        }
        return lines
    }
}
