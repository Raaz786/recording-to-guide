import SwiftUI

@main
struct RecordingToGuideApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var model = AppModel()

    var body: some Scene {
        Window("Recording to Guide", id: "main") {
            ContentView()
                .environmentObject(model)
                .task { await Snapshot.runIfRequested(model: model) }
        }
        .defaultSize(width: 900, height: 720)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}
