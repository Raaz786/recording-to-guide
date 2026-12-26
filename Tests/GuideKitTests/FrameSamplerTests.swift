import Foundation
import Testing
@testable import GuideKit

@Suite struct FrameSamplerTests {
    private let screens = [
        TestVideo.Screen(text: "Open Settings", grey: 0.95),
        TestVideo.Screen(text: "Press Save", grey: 0.2),
    ]

    @Test func readsTheDuration() async throws {
        let url = try await TestVideo.make(screens: screens)
        defer { try? FileManager.default.removeItem(at: url) }
        let duration = try await FrameSampler(url: url).duration()
        #expect(abs(duration - 4.0) < 0.2)
    }

    @Test func samplesOneThumbnailPerInterval() async throws {
        let url = try await TestVideo.make(screens: screens)
        defer { try? FileManager.default.removeItem(at: url) }
        let frames = try await FrameSampler(url: url).signatures(interval: 0.5)
        #expect(frames.map(\.time) == [0, 0.5, 1.0, 1.5, 2.0, 2.5, 3.0, 3.5])
        #expect(frames.allSatisfy { $0.pixels.count == FrameSampler.signatureWidth * FrameSampler.signatureHeight })
        #expect(frames[0].difference(from: frames[1]) < 0.004)
        #expect(frames[3].difference(from: frames[4]) > 0.5)
    }

    @Test func extractsAFullSizeFrame() async throws {
        let url = try await TestVideo.make(screens: screens)
        defer { try? FileManager.default.removeItem(at: url) }
        let image = try await FrameSampler(url: url).image(at: 1.0)
        #expect(image.width == TestVideo.width)
        #expect(image.height == TestVideo.height)
    }

    @Test func rejectsAFileThatIsNotAVideo() async throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("rtg-test-\(UUID().uuidString).txt")
        try "not a video".write(to: url, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: url) }
        await #expect(throws: GuideError.notAVideo(url.lastPathComponent)) {
            _ = try await FrameSampler(url: url).duration()
        }
    }
}
