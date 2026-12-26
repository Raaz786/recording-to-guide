import Darwin
import Foundation
import GuideKit

// A system function without a public header. Browsers and developer tools use it for the same purpose.
@_silgen_name("responsibility_spawnattrs_setdisclaim")
private func responsibility_spawnattrs_setdisclaim(
    _ attributes: UnsafeMutablePointer<posix_spawnattr_t?>, _ disclaim: Int32
) -> Int32

/// Transcribes by running a second copy of `rtg` as a helper process.
///
/// macOS decides privacy permissions by the "responsible" process, which is normally the app that
/// launched us (Terminal, an editor). That app carries no speech-recognition usage text, so asking for
/// speech permission from under it makes macOS stop the process on the spot.
///
/// The helper is started with responsibility disclaimed, so it answers for itself using the Info.plist
/// embedded in the binary, and macOS shows the normal permission prompt. Only the helper is disclaimed:
/// the main process keeps the file access of the app that launched it, and survives if the helper is stopped.
struct HelperTranscriber: Transcriber {
    /// First argument of the helper process: `rtg --transcribe-audio <audio file> <locale>`.
    static let flag = "--transcribe-audio"

    let localeIdentifier: String

    func transcribe(url: URL) async throws -> [SpokenSegment] {
        let audio = try await AudioExtractor.export(from: url)
        defer { try? FileManager.default.removeItem(at: audio) }

        guard let result = Self.runHelper(arguments: [Self.flag, audio.path, localeIdentifier]) else {
            throw HelperError.couldNotStart
        }
        switch result.exitCode {
        case 0: return try JSONDecoder().decode([SpokenSegment].self, from: result.output)
        case 2: throw TranscriptionError.notAuthorized
        case 3: throw TranscriptionError.localeUnsupported(localeIdentifier)
        default: throw HelperError.stopped
        }
    }

    /// The helper process itself: transcribes the audio file, prints the phrases as JSON, and exits.
    static func runAsHelper(audioPath: String, localeIdentifier: String) async -> Never {
        let transcriber = AppleSpeechTranscriber(locale: Locale(identifier: localeIdentifier))
        do {
            let segments = try await transcriber.transcribeAudio(at: URL(fileURLWithPath: audioPath))
            FileHandle.standardOutput.write(try JSONEncoder().encode(segments))
            exit(0)
        } catch TranscriptionError.notAuthorized {
            exit(2)
        } catch TranscriptionError.localeUnsupported {
            exit(3)
        } catch {
            exit(4)
        }
    }

    /// Runs this executable again as its own responsible process and collects what it prints.
    /// `exitCode` is -1 if the helper was stopped by a signal.
    private static func runHelper(arguments: [String]) -> (exitCode: Int32, output: Data)? {
        guard let path = Bundle.main.executablePath else { return nil }

        var attributes: posix_spawnattr_t?
        guard posix_spawnattr_init(&attributes) == 0 else { return nil }
        defer { posix_spawnattr_destroy(&attributes) }
        guard responsibility_spawnattrs_setdisclaim(&attributes, 1) == 0 else { return nil }

        let pipe = Pipe()
        var actions: posix_spawn_file_actions_t?
        guard posix_spawn_file_actions_init(&actions) == 0 else { return nil }
        defer { posix_spawn_file_actions_destroy(&actions) }
        posix_spawn_file_actions_adddup2(&actions, pipe.fileHandleForWriting.fileDescriptor, STDOUT_FILENO)
        posix_spawn_file_actions_addclose(&actions, pipe.fileHandleForReading.fileDescriptor)

        let argv: [UnsafeMutablePointer<CChar>?] = ([path] + arguments).map { strdup($0) } + [nil]
        defer { argv.forEach { free($0) } }

        var child: pid_t = 0
        guard posix_spawn(&child, path, &actions, &attributes, argv, environ) == 0 else { return nil }
        try? pipe.fileHandleForWriting.close()
        let output = pipe.fileHandleForReading.readDataToEndOfFile()

        var status: Int32 = 0
        waitpid(child, &status, 0)
        let wasSignalled = status & 0x7f != 0
        return (wasSignalled ? -1 : (status >> 8) & 0xff, output)
    }
}

enum HelperError: Error, LocalizedError {
    case couldNotStart
    case stopped

    var errorDescription: String? {
        switch self {
        case .couldNotStart: return "the speech helper could not be started."
        case .stopped: return "macOS stopped speech recognition before it finished."
        }
    }
}
