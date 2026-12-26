import AVFoundation
import CoreGraphics
import CoreText
import Foundation

/// Generates a short screen-recording-like video for tests.
enum TestVideo {
    struct Screen {
        let text: String
        /// Background brightness, 0 (black) to 1 (white).
        let grey: CGFloat
    }

    static let width = 640
    static let height = 400

    /// Writes a `.mov` to the temporary folder and returns its URL. The caller deletes it.
    static func make(screens: [Screen], secondsPerScreen: Double = 2, fps: Int32 = 10) async throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("rtg-test-\(UUID().uuidString).mov")
        let writer = try AVAssetWriter(outputURL: url, fileType: .mov)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: width,
            AVVideoHeightKey: height,
        ])
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: width,
            kCVPixelBufferHeightKey as String: height,
        ])
        writer.add(input)
        guard writer.startWriting() else { throw writer.error ?? CocoaError(.fileWriteUnknown) }
        writer.startSession(atSourceTime: .zero)

        var frame: Int64 = 0
        for screen in screens {
            let buffer = try pixelBuffer(for: screen)
            for _ in 0..<Int(secondsPerScreen * Double(fps)) {
                while !input.isReadyForMoreMediaData {
                    try await Task.sleep(nanoseconds: 5_000_000)
                }
                adaptor.append(buffer, withPresentationTime: CMTime(value: frame, timescale: fps))
                frame += 1
            }
        }
        input.markAsFinished()
        await writer.finishWriting()
        guard writer.status == .completed else { throw writer.error ?? CocoaError(.fileWriteUnknown) }
        return url
    }

    /// The same picture a screen has in the video, as an image.
    static func image(for screen: Screen) -> CGImage {
        let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: bitmapInfo
        )!
        draw(screen, in: context)
        return context.makeImage()!
    }

    private static let bitmapInfo = CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue

    private static func draw(_ screen: Screen, in context: CGContext) {
        context.setFillColor(CGColor(gray: screen.grey, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let attributes: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): CTFontCreateWithName("Helvetica" as CFString, 48, nil),
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(gray: screen.grey > 0.5 ? 0 : 1, alpha: 1),
        ]
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: screen.text, attributes: attributes))
        context.textPosition = CGPoint(x: 40, y: height / 2)
        CTLineDraw(line, context)
    }

    private static func pixelBuffer(for screen: Screen) throws -> CVPixelBuffer {
        var created: CVPixelBuffer?
        let options = [
            kCVPixelBufferCGImageCompatibilityKey: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey: true,
        ] as CFDictionary
        CVPixelBufferCreate(kCFAllocatorDefault, width, height, kCVPixelFormatType_32BGRA, options, &created)
        guard let buffer = created else { throw CocoaError(.fileWriteUnknown) }
        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
        guard let context = CGContext(
            data: CVPixelBufferGetBaseAddress(buffer), width: width, height: height, bitsPerComponent: 8,
            bytesPerRow: CVPixelBufferGetBytesPerRow(buffer),
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: bitmapInfo
        ) else { throw CocoaError(.fileWriteUnknown) }
        draw(screen, in: context)
        return buffer
    }
}
