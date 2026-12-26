import AppKit
import GuideKit
import SwiftUI
import UniformTypeIdentifiers

/// Everything the app knows and can do. The views display this and call its methods.
@MainActor
final class AppModel: ObservableObject {
    enum Phase: Equatable {
        /// Waiting for a recording.
        case empty
        /// Converting a recording. The text says what is happening.
        case working(String)
        /// A guide is open for editing.
        case ready
        /// The recording could not be converted. The text says why.
        case failed(String)
    }

    @Published var phase: Phase = .empty
    /// The guide being edited. Steps keep their original numbers until export.
    @Published var result = GuideResult(guide: Guide(title: "", steps: []), images: [:])
    /// Decoded screenshots by image name, for display.
    @Published private(set) var screenshots: [String: NSImage] = [:]
    @Published var exportError: String?

    /// Converts a recording. `narrationLocale` is a locale identifier, or "" to ignore the audio.
    func open(_ url: URL, narrationLocale: String) {
        phase = .working("Reading the recording")
        let transcriber: (any Transcriber)? = narrationLocale.isEmpty
            ? nil
            : AppleSpeechTranscriber(locale: Locale(identifier: narrationLocale))

        Task {
            do {
                let result = try await GuidePipeline(transcriber: transcriber).run(url: url) { status in
                    // The pipeline reports progress from a background thread.
                    Task { @MainActor in
                        if case .working = self.phase { self.phase = .working(status) }
                    }
                }
                self.result = result
                self.screenshots = result.images.compactMapValues { NSImage(data: $0) }
                self.phase = .ready
            } catch {
                self.phase = .failed(error.localizedDescription)
            }
        }
    }

    /// Lets the user pick a recording with the standard open panel.
    func chooseRecording(narrationLocale: String) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.movie]
        panel.allowsMultipleSelection = false
        panel.message = "Choose a screen recording"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        open(url, narrationLocale: narrationLocale)
    }

    func deleteStep(id: Int) {
        result.guide.steps.removeAll { $0.id == id }
    }

    /// Discards the open guide and goes back to the drop screen.
    func startOver() {
        result = GuideResult(guide: Guide(title: "", steps: []), images: [:])
        screenshots = [:]
        phase = .empty
    }

    /// Asks where to save, then writes the guide and shows it in Finder.
    func export(_ format: GuideFormat) {
        let final = result.renumbered()
        let title = final.guide.title.trimmingCharacters(in: .whitespacesAndNewlines)
        let name = (title.isEmpty ? "Guide" : title)
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ":", with: "-")

        let panel = NSSavePanel()
        panel.canCreateDirectories = true
        switch format {
        case .html:
            panel.allowedContentTypes = [.html]
            panel.nameFieldStringValue = name + ".html"
        case .markdown:
            panel.message = "Name the guide folder. It will hold guide.md and an images folder."
            panel.nameFieldStringValue = name + " guide"
        }
        guard panel.runModal() == .OK, let url = panel.url else { return }

        do {
            switch format {
            case .html:
                try GuideExporter.html(for: final.guide, images: final.images)
                    .write(to: url, atomically: true, encoding: .utf8)
                NSWorkspace.shared.activateFileViewerSelecting([url])
            case .markdown:
                let file = try GuideExporter.write(guide: final.guide, images: final.images, to: url, format: .markdown)
                NSWorkspace.shared.activateFileViewerSelecting([file])
            }
        } catch {
            exportError = error.localizedDescription
        }
    }
}
