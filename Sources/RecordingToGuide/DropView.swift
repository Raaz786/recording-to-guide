import SwiftUI

/// The first screen: drop or choose a recording, and say what language the narration is in.
struct DropView: View {
    @EnvironmentObject private var model: AppModel
    /// Locale identifier of the narration, or "" to ignore the audio. Remembered between launches.
    @AppStorage("narrationLocale") private var narrationLocale = "en-US"
    @State private var isTargeted = false

    /// Why the last recording could not be converted, if it could not.
    let errorMessage: String?

    var body: some View {
        VStack(spacing: 24) {
            VStack(spacing: 12) {
                Image(systemName: "film.stack")
                    .font(.system(size: 44))
                    .foregroundStyle(.secondary)
                Text("Drop a screen recording here")
                    .font(.title2.weight(.semibold))
                Text("You get a step-by-step guide with a screenshot for each step. Nothing leaves this Mac.")
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Button("Choose Recording…") {
                    model.chooseRecording(narrationLocale: narrationLocale)
                }
                .controlSize(.large)
                .keyboardShortcut("o")
                .padding(.top, 4)
            }
            .padding(40)
            .frame(maxWidth: 520)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .strokeBorder(
                        isTargeted ? Color.accentColor : Color.secondary.opacity(0.4),
                        style: StrokeStyle(lineWidth: 2, dash: [8, 6])
                    )
            )

            VStack(spacing: 6) {
                Picker("Narration", selection: $narrationLocale) {
                    Text("None, use on-screen text").tag("")
                    ForEach(NarrationLanguages.all) { language in
                        Text(language.name).tag(language.id)
                    }
                }
                .frame(maxWidth: 360)
                Text("If you talk in the recording, pick the language you speak. For any other language, choose None.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            if let errorMessage {
                Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.red)
            }
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .dropDestination(for: URL.self) { urls, _ in
            guard let url = urls.first else { return false }
            model.open(url, narrationLocale: narrationLocale)
            return true
        } isTargeted: { targeted in
            isTargeted = targeted
        }
        .onAppear {
            // A remembered language may not be available on this Mac.
            if !narrationLocale.isEmpty, !NarrationLanguages.isAvailable(narrationLocale) {
                narrationLocale = ""
            }
        }
    }
}
