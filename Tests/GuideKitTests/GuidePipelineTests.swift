import Foundation
import Testing
@testable import GuideKit

private struct StubTranscriber: Transcriber {
    let segments: [SpokenSegment]
    func transcribe(url: URL) async throws -> [SpokenSegment] { segments }
}

private struct FailingTranscriber: Transcriber {
    func transcribe(url: URL) async throws -> [SpokenSegment] { throw TranscriptionError.notAuthorized }
}

@Suite struct GuidePipelineTests {
    private let screens = [
        TestVideo.Screen(text: "Open Settings", grey: 0.95),
        TestVideo.Screen(text: "Choose Export", grey: 0.6),
        TestVideo.Screen(text: "Press Save", grey: 0.2),
    ]

    @Test func aSilentRecordingBecomesStepsWithScreenText() async throws {
        let url = try await TestVideo.make(screens: screens)
        defer { try? FileManager.default.removeItem(at: url) }

        let result = try await GuidePipeline().run(url: url, title: "My guide")

        #expect(result.guide.title == "My guide")
        #expect(result.guide.steps.map(\.text) == [
            "On screen: Open Settings",
            "New on screen: Choose Export",
            "New on screen: Press Save",
        ])
        #expect(result.guide.steps.allSatisfy { $0.source == .screenText })
        #expect(result.images.keys.sorted() == ["step-01.png", "step-02.png", "step-03.png"])
        #expect(result.guide.notes.isEmpty)
    }

    @Test func theTitleDefaultsToTheFileName() async throws {
        let url = try await TestVideo.make(screens: [screens[0]])
        defer { try? FileManager.default.removeItem(at: url) }
        let result = try await GuidePipeline().run(url: url)
        #expect(result.guide.title == url.deletingPathExtension().lastPathComponent)
    }

    @Test func narrationBecomesTheStepText() async throws {
        let url = try await TestVideo.make(screens: screens)
        defer { try? FileManager.default.removeItem(at: url) }
        let transcriber = StubTranscriber(segments: [
            SpokenSegment(start: 0.2, end: 1.0, text: "First, open settings."),
            SpokenSegment(start: 2.4, end: 3.2, text: "Then choose export."),
        ])

        let result = try await GuidePipeline(transcriber: transcriber).run(url: url)

        #expect(result.guide.steps.map(\.text) == [
            "First, open settings.",
            "Then choose export.",
            "New on screen: Press Save",
        ])
        #expect(result.guide.steps.map(\.source) == [.spoken, .spoken, .screenText])
    }

    @Test func aTranscriptionFailureFallsBackToScreenTextWithANote() async throws {
        let url = try await TestVideo.make(screens: screens)
        defer { try? FileManager.default.removeItem(at: url) }

        let result = try await GuidePipeline(transcriber: FailingTranscriber()).run(url: url)

        #expect(result.guide.steps.count == 3)
        #expect(result.guide.steps.allSatisfy { $0.source == .screenText })
        #expect(result.guide.notes.count == 1)
        #expect(result.guide.notes[0].hasPrefix("Narration was skipped:"))
    }

    @Test func silenceIsReportedInANote() async throws {
        let url = try await TestVideo.make(screens: screens)
        defer { try? FileManager.default.removeItem(at: url) }
        let result = try await GuidePipeline(transcriber: StubTranscriber(segments: [])).run(url: url)
        #expect(result.guide.notes == ["No speech was found, so the steps use on-screen text."])
    }
}
