import AVFoundation
import Foundation
import Speech

/// Turns the narration of a recording into timed phrases.
public protocol Transcriber: Sendable {
    /// Phrases spoken in the recording, in time order. Empty when nothing was said.
    func transcribe(url: URL) async throws -> [SpokenSegment]
}

public enum TranscriptionError: Error, LocalizedError, Equatable {
    case noAudioTrack
    case notAuthorized
    case localeUnsupported(String)
    case audioExportFailed

    public var errorDescription: String? {
        switch self {
        case .noAudioTrack:
            return "the recording has no audio track."
        case .notAuthorized:
            return "speech recognition is not allowed. Turn it on in System Settings > Privacy & Security > Speech Recognition."
        case .localeUnsupported(let identifier):
            return "on-device speech recognition is not available for \(identifier)."
        case .audioExportFailed:
            return "the audio could not be read from the recording."
        }
    }
}

/// Transcribes with Apple's on-device speech recognition. Nothing leaves the Mac.
public struct AppleSpeechTranscriber: Transcriber {
    public let locale: Locale

    public init(locale: Locale = Locale(identifier: "en-US")) {
        self.locale = locale
    }

    public func transcribe(url: URL) async throws -> [SpokenSegment] {
        let asset = AVURLAsset(url: url)
        guard try await !asset.loadTracks(withMediaType: .audio).isEmpty else {
            throw TranscriptionError.noAudioTrack
        }
        guard let recognizer = SFSpeechRecognizer(locale: locale), recognizer.supportsOnDeviceRecognition else {
            throw TranscriptionError.localeUnsupported(locale.identifier)
        }
        guard await Self.authorize() else {
            throw TranscriptionError.notAuthorized
        }
        let audio = try await Self.exportAudio(from: asset)
        defer { try? FileManager.default.removeItem(at: audio) }
        let words = await Self.recognize(audio: audio, with: recognizer)
        return SpeechGrouping.phrases(from: words)
    }

    private static func authorize() async -> Bool {
        await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status == .authorized)
            }
        }
    }

    private static func exportAudio(from asset: AVURLAsset) async throws -> URL {
        let output = FileManager.default.temporaryDirectory.appendingPathComponent("rtg-audio-\(UUID().uuidString).m4a")
        guard let session = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetAppleM4A) else {
            throw TranscriptionError.audioExportFailed
        }
        session.outputURL = output
        session.outputFileType = .m4a
        await session.export()
        guard session.status == .completed else { throw TranscriptionError.audioExportFailed }
        return output
    }

    /// Timed words. An error from the recognizer (it reports "no speech" as one) ends the task with the words so far.
    private static func recognize(audio: URL, with recognizer: SFSpeechRecognizer) async -> [SpokenSegment] {
        let request = SFSpeechURLRecognitionRequest(url: audio)
        request.requiresOnDeviceRecognition = true
        request.shouldReportPartialResults = false
        request.addsPunctuation = true

        return await withCheckedContinuation { continuation in
            var words: [SpokenSegment] = []
            var finished = false
            recognizer.recognitionTask(with: request) { result, error in
                guard !finished else { return }
                if let result {
                    words += result.bestTranscription.segments.map {
                        SpokenSegment(start: $0.timestamp, end: $0.timestamp + $0.duration, text: $0.substring)
                    }
                    guard result.isFinal else { return }
                } else if error == nil {
                    return
                }
                finished = true
                continuation.resume(returning: words)
            }
        }
    }
}
