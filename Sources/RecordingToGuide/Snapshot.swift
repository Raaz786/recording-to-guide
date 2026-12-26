import AppKit

/// Development aid: `RecordingToGuide --snapshot <png> [--recording <file>]` saves a picture of the window and quits.
///
/// The recording needs its own flag: AppKit treats a bare path on the command line as a document to open,
/// and then does not show the window.
enum Snapshot {
    @MainActor
    static func runIfRequested(model: AppModel) async {
        let arguments = CommandLine.arguments
        guard let flag = arguments.firstIndex(of: "--snapshot"), arguments.count > flag + 1 else { return }
        let output = URL(fileURLWithPath: arguments[flag + 1])

        if let recording = arguments.firstIndex(of: "--recording"), arguments.count > recording + 1 {
            model.open(URL(fileURLWithPath: arguments[recording + 1]), narrationLocale: "")
            while case .working = model.phase {
                try? await Task.sleep(nanoseconds: 200_000_000)
            }
        }
        // Let the window finish laying out and drawing.
        try? await Task.sleep(nanoseconds: 1_000_000_000)

        if let view = NSApp.windows.first(where: { $0.isVisible })?.contentView,
           let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds),
           let context = NSGraphicsContext(bitmapImageRep: bitmap) {
            // Draw with the window's own appearance (light or dark), on the window's background colour.
            // Without this, controls are drawn for light mode and the background is left transparent.
            view.effectiveAppearance.performAsCurrentDrawingAppearance {
                NSGraphicsContext.saveGraphicsState()
                NSGraphicsContext.current = context
                NSColor.windowBackgroundColor.setFill()
                view.bounds.fill()
                NSGraphicsContext.restoreGraphicsState()
                view.cacheDisplay(in: view.bounds, to: bitmap)
            }
            try? bitmap.representation(using: .png, properties: [:])?.write(to: output)
        }
        NSApp.terminate(nil)
    }
}
