import GuideKit
import SwiftUI

/// The guide, open for editing: change the title and step text, delete steps, export.
struct GuideEditorView: View {
    @EnvironmentObject private var model: AppModel
    @State private var isConfirmingStartOver = false

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 28) {
                    ForEach(model.result.guide.notes, id: \.self) { note in
                        Label(note, systemImage: "info.circle")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(Array(model.result.guide.steps.enumerated()), id: \.element.id) { index, step in
                        StepCard(
                            position: index + 1,
                            text: text(for: step.id),
                            image: model.screenshots[step.imageName],
                            onDelete: { model.deleteStep(id: step.id) }
                        )
                    }
                }
                .padding(24)
                .frame(maxWidth: 820)
                .frame(maxWidth: .infinity)
            }
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            TextField("Guide title", text: $model.result.guide.title)
                .textFieldStyle(.plain)
                .font(.title2.weight(.semibold))
            Text(stepCount)
                .foregroundStyle(.secondary)
                .fixedSize()
            Button("New Guide") {
                isConfirmingStartOver = true
            }
            Menu("Export") {
                Button("Markdown Folder…") { model.export(.markdown) }
                Button("HTML File…") { model.export(.html) }
            }
            .menuStyle(.button)
            .buttonStyle(.borderedProminent)
            .fixedSize()
            .disabled(model.result.guide.steps.isEmpty)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 12)
        .confirmationDialog("Discard this guide?", isPresented: $isConfirmingStartOver) {
            Button("Discard Guide", role: .destructive) { model.startOver() }
        } message: {
            Text("Your edits are lost unless you have exported the guide.")
        }
    }

    private var stepCount: String {
        let count = model.result.guide.steps.count
        return count == 1 ? "1 step" : "\(count) steps"
    }

    /// A binding to one step's text, found by the step's id so it survives deletions around it.
    private func text(for id: Int) -> Binding<String> {
        Binding(
            get: { model.result.guide.steps.first { $0.id == id }?.text ?? "" },
            set: { newValue in
                guard let index = model.result.guide.steps.firstIndex(where: { $0.id == id }) else { return }
                model.result.guide.steps[index].text = newValue
            }
        )
    }
}

/// One step: its number, editable text, screenshot, and a delete button.
struct StepCard: View {
    /// The step's position in the guide, starting at 1.
    let position: Int
    @Binding var text: String
    let image: NSImage?
    let onDelete: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Step \(position)")
                    .font(.headline)
                Spacer()
                Button(role: .destructive, action: onDelete) {
                    Label("Delete Step", systemImage: "trash")
                }
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
                .help("Delete this step")
            }
            // The plain style wraps onto more lines; the rounded-border style stays on one line and clips.
            TextField(GuideExporter.placeholder, text: $text, axis: .vertical)
                .textFieldStyle(.plain)
                .lineLimit(1...8)
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(.separator))
            if let image {
                Image(nsImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(.separator))
            }
        }
    }
}
