import Foundation
import Testing
@testable import GuideKit

@Suite struct AudioExtractorTests {
    @Test func aRecordingWithoutSoundHasNoAudioTrack() async throws {
        let url = try await TestVideo.make(screens: [.init(text: "Open Settings", grey: 0.95)])
        defer { try? FileManager.default.removeItem(at: url) }
        await #expect(throws: TranscriptionError.noAudioTrack) {
            _ = try await AudioExtractor.export(from: url)
        }
    }

    @Test func spokenSegmentsSurviveARoundTripThroughJSON() throws {
        let segments = [SpokenSegment(start: 0.5, end: 1.25, text: "Open settings.")]
        let decoded = try JSONDecoder().decode([SpokenSegment].self, from: JSONEncoder().encode(segments))
        #expect(decoded == segments)
    }
}
