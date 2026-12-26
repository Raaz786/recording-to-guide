import AppKit

/// Development aid: `RecordingToGuide --snapshot <png> [recording]` saves a picture of the window and quits.
enum Snapshot {
    @MainActor
    static func runIfRequested(model: AppModel) async {
        let arguments = CommandLine.arguments
        guard let flag = arguments.firstIndex(of: "--snapshot"), arguments.count > flag + 1 else { return }
        let output = URL(fileURLWithPath: arguments[flag + 1])

        if arguments.count > flag + 2 {
            model.open(URL(fileURLWithPath: arguments[flag + 2]), narrationLocale: "")
            while case .working = model.phase {
                try? await Task.sleep(nanoseconds: 200_000_000)
            }
        }
        // Let the window finish laying out and drawing.
        try? await Task.sleep(nanoseconds: 1_000_000_000)

        if let view = NSApp.windows.first(where: { $0.isVisible })?.contentView,
           let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) {
            view.cacheDisplay(in: view.bounds, to: bitmap)
            try? bitmap.representation(using: .png, properties: [:])?.write(to: output)
        }
        NSApp.terminate(nil)
    }
}
