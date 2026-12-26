import AVFoundation
import CoreGraphics
import Foundation

/// Reads frames from a recording: small thumbnails for comparison, full-size frames for screenshots.
public struct FrameSampler {
    public static let signatureWidth = 96
    public static let signatureHeight = 60

    private let asset: AVURLAsset

    public init(url: URL) {
        asset = AVURLAsset(url: url)
    }

    /// Length of the recording in seconds. Throws `GuideError.notAVideo` if the file has no readable video.
    public func duration() async throws -> Double {
        let name = asset.url.lastPathComponent
        do {
            guard try await !asset.loadTracks(withMediaType: .video).isEmpty else {
                throw GuideError.notAVideo(name)
            }
            return try await asset.load(.duration).seconds
        } catch {
            throw GuideError.notAVideo(name)
        }
    }

    /// One thumbnail every `interval` seconds, in time order.
    public func signatures(interval: Double = 0.5) async throws -> [FrameSignature] {
        let duration = try await duration()
        let times = stride(from: 0, to: duration, by: interval).map {
            CMTime(seconds: $0, preferredTimescale: 600)
        }
        let generator = makeGenerator()
        generator.maximumSize = CGSize(width: Self.signatureWidth * 2, height: Self.signatureHeight * 2)

        var frames: [FrameSignature] = []
        for await result in generator.images(for: times) {
            guard let image = try? result.image else { continue }
            frames.append(FrameSignature(time: result.requestedTime.seconds, pixels: Self.greyscale(image)))
        }
        return frames.sorted { $0.time < $1.time }
    }

    /// The full-size frame at `time` seconds.
    public func image(at time: Double) async throws -> CGImage {
        try await makeGenerator().image(at: CMTime(seconds: time, preferredTimescale: 600)).image
    }

    private func makeGenerator() -> AVAssetImageGenerator {
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero
        return generator
    }

    /// The image squeezed to a fixed-size greyscale grid, row by row.
    static func greyscale(_ image: CGImage) -> [UInt8] {
        let width = signatureWidth
        let height = signatureHeight
        var pixels = [UInt8](repeating: 0, count: width * height)
        pixels.withUnsafeMutableBytes { buffer in
            guard let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
                space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue
            ) else { return }
            context.interpolationQuality = .low
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        }
        return pixels
    }
}
