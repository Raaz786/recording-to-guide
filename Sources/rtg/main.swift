import Foundation
import GuideKit

let usage = """
rtg: turn a screen recording into a step-by-step guide.

Usage: rtg <recording> [options]

Options:
  --out <folder>      Where to write the guide.
                      Default: "<recording name> guide", next to the recording.
  --format <md|html>  md: Markdown with an images folder (default). html: one file.
  --title <text>      Guide title. Default: the recording's file name.
  --locale <id>       Language of the narration, such as en-US or en-IN. Default: en-US.
  --no-speech         Ignore the audio and use on-screen text only.
  --help              Show this message.
"""

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(1)
}

var arguments = Array(CommandLine.arguments.dropFirst())

// Internal mode: this process is the speech helper. See SpeechHelper.swift.
if arguments.count == 3, arguments[0] == HelperTranscriber.flag {
    await HelperTranscriber.runAsHelper(audioPath: arguments[1], localeIdentifier: arguments[2])
}

func value(for option: String) -> String {
    guard !arguments.isEmpty else { fail("Missing value for \(option).") }
    return arguments.removeFirst()
}

var input: String?
var out: String?
var format = GuideFormat.markdown
var title: String?
var locale = "en-US"
var useSpeech = true

while !arguments.isEmpty {
    let argument = arguments.removeFirst()
    switch argument {
    case "--help", "-h":
        print(usage)
        exit(0)
    case "--out":
        out = value(for: argument)
    case "--format":
        guard let parsed = GuideFormat(rawValue: value(for: argument)) else { fail("--format must be md or html.") }
        format = parsed
    case "--title":
        title = value(for: argument)
    case "--locale":
        locale = value(for: argument)
    case "--no-speech":
        useSpeech = false
    default:
        if argument.hasPrefix("--") { fail("Unknown option \(argument).\n\n\(usage)") }
        input = argument
    }
}

// Show progress as it happens, also when the output is piped.
setlinebuf(stdout)

guard let input else { fail(usage) }
let recording = URL(fileURLWithPath: input)
guard FileManager.default.fileExists(atPath: recording.path) else { fail("No file at \(recording.path).") }

let folder = out.map { URL(fileURLWithPath: $0) }
    ?? recording.deletingLastPathComponent()
        .appendingPathComponent(recording.deletingPathExtension().lastPathComponent + " guide")

let transcriber: (any Transcriber)? = useSpeech ? HelperTranscriber(localeIdentifier: locale) : nil
let pipeline = GuidePipeline(transcriber: transcriber)

do {
    let result = try await pipeline.run(url: recording, title: title) { print($0 + "...") }
    let file = try GuideExporter.write(guide: result.guide, images: result.images, to: folder, format: format)
    for note in result.guide.notes {
        print("Note: \(note)")
    }
    print("Wrote \(result.guide.steps.count) step\(result.guide.steps.count == 1 ? "" : "s") to \(file.path)")
} catch {
    fail("Could not make the guide: \(error.localizedDescription)")
}
