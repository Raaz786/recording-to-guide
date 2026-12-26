import AppKit

/// Development aid: saves a picture of the window and quits.
///
///     RecordingToGuide --snapshot <png> [--recording <file>] [--narration <locale>]
///                      [--width <points> --height <points>] [--scroll <points>]
///
/// - `--recording` opens a recording first and waits until it is converted. It needs its own flag:
///   AppKit treats a bare path on the command line as a document to open, and then does not show the window.
/// - `--narration` transcribes the recording's speech in that language, such as `en-US`. Without it the audio is ignored.
/// - `--width` and `--height` set the size of the window's content before the picture is taken.
/// - `--scroll` scrolls the step list down by that many points first. Without it the list is at the top.
enum Snapshot {
    @MainActor
    static func runIfRequested(model: AppModel) async {
        guard let output = value(of: "--snapshot").map({ URL(fileURLWithPath: $0) }) else { return }

        if let width = value(of: "--width").flatMap(Double.init), let height = value(of: "--height").flatMap(Double.init) {
            visibleWindow()?.setContentSize(NSSize(width: width, height: height))
        }

        if let recording = value(of: "--recording") {
            model.open(URL(fileURLWithPath: recording), narrationLocale: value(of: "--narration") ?? "")
            while case .working = model.phase {
                try? await Task.sleep(nanoseconds: 200_000_000)
            }
        }
        // Let the window finish laying out and drawing.
        try? await Task.sleep(nanoseconds: 1_000_000_000)

        // Always place the list explicitly: after a resize it can rest a few points away from the top.
        if let view = visibleWindow()?.contentView, let document = firstScrollView(in: view)?.documentView {
            let offset = value(of: "--scroll").flatMap(Double.init) ?? 0
            document.scroll(NSPoint(x: 0, y: offset))
            try? await Task.sleep(nanoseconds: 1_000_000_000)
        }

        if let view = visibleWindow()?.contentView,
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

    /// The argument that follows `flag` on the command line, if both are there.
    private static func value(of flag: String) -> String? {
        let arguments = CommandLine.arguments
        guard let index = arguments.firstIndex(of: flag), arguments.count > index + 1 else { return nil }
        return arguments[index + 1]
    }

    @MainActor
    private static func visibleWindow() -> NSWindow? {
        NSApp.windows.first { $0.isVisible }
    }

    @MainActor
    private static func firstScrollView(in view: NSView) -> NSScrollView? {
        if let scrollView = view as? NSScrollView { return scrollView }
        for subview in view.subviews {
            if let found = firstScrollView(in: subview) { return found }
        }
        return nil
    }
}
