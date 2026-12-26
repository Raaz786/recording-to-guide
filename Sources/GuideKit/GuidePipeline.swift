import CoreGraphics
import Foundation

/// A finished guide and its screenshots (PNG data by image name).
public struct GuideResult: Sendable {
    public var guide: Guide
    public var images: [String: Data]

    public init(guide: Guide, images: [String: Data]) {
        self.guide = guide
        self.images = images
    }
}

/// Runs the whole conversion: recording in, guide out.
public struct GuidePipeline {
    /// Seconds between the thumbnails used to detect scenes.
    public var interval = 0.5
    public var detector = SceneDetector()
    /// Screenshots wider than this are scaled down.
    public var maxImageWidth = 1600
    /// Leave `nil` to ignore the audio.
    public var transcriber: (any Transcriber)?

    public init(transcriber: (any Transcriber)? = nil) {
        self.transcriber = transcriber
    }

    /// - Parameters:
    ///   - title: The guide's title. Defaults to the recording's file name.
    ///   - progress: Called with a short status line as each stage starts.
    public func run(url: URL, title: String? = nil, progress: (String) -> Void = { _ in }) async throws -> GuideResult {
        let sampler = FrameSampler(url: url)

        progress("Reading the recording")
        let frames = try await sampler.signatures(interval: interval)
        let scenes = detector.scenes(from: frames)
        guard !scenes.isEmpty else { throw GuideError.notAVideo(url.lastPathComponent) }

        progress("Found \(scenes.count) step\(scenes.count == 1 ? "" : "s"), reading the screen")
        var images: [String: Data] = [:]
        var screenText: [[String]] = []
        for (index, scene) in scenes.enumerated() {
            let image = try await sampler.image(at: scene.screenshotTime)
            screenText.append((try? ScreenTextReader.lines(in: image)) ?? [])
            let scaled = ImageCoding.scaled(image, maxWidth: maxImageWidth)
            images[GuideStep.imageName(for: index + 1)] = try ImageCoding.png(scaled)
        }

        var spoken: [SpokenSegment] = []
        var notes: [String] = []
        if let transcriber {
            progress("Listening for narration")
            do {
                spoken = try await transcriber.transcribe(url: url)
                if spoken.isEmpty {
                    notes.append("No speech was found, so the steps use on-screen text.")
                }
            } catch {
                notes.append("Narration was skipped: \(error.localizedDescription)")
            }
        }

        let steps = StepBuilder.build(scenes: scenes, spoken: spoken, screenText: screenText)
        let guide = Guide(
            title: title ?? url.deletingPathExtension().lastPathComponent,
            steps: steps,
            notes: notes
        )
        return GuideResult(guide: guide, images: images)
    }
}
