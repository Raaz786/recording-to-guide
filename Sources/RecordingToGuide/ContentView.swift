import SwiftUI

/// Shows the screen that matches what the app is doing.
struct ContentView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        Group {
            switch model.phase {
            case .empty:
                DropView(errorMessage: nil)
            case .failed(let message):
                DropView(errorMessage: message)
            case .working(let status):
                WorkingView(status: status)
            case .ready:
                GuideEditorView()
            }
        }
        .frame(minWidth: 720, minHeight: 520)
        .alert(
            "The guide could not be exported",
            isPresented: Binding(
                get: { model.exportError != nil },
                set: { isPresented in if !isPresented { model.exportError = nil } }
            )
        ) {
            Button("OK") {}
        } message: {
            Text(model.exportError ?? "")
        }
    }
}

/// Shown while a recording is being converted.
struct WorkingView: View {
    let status: String

    var body: some View {
        VStack(spacing: 16) {
            ProgressView()
                .controlSize(.large)
            Text(status + "…")
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
