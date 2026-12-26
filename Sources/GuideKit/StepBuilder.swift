import Foundation

/// Turns scenes into guide steps, choosing the best available text for each.
public enum StepBuilder {
    /// - Parameters:
    ///   - spoken: Phrases from the narration, if any.
    ///   - screenText: Text lines read from each scene's screenshot, most prominent first. Same order as `scenes`.
    public static func build(
        scenes: [Scene],
        spoken: [SpokenSegment],
        screenText: [[String]],
        maxScreenLines: Int = 3
    ) -> [GuideStep] {
        guard !scenes.isEmpty else { return [] }

        // A phrase belongs to the last scene that had started by the phrase's midpoint.
        var phrasesByScene = [[String]](repeating: [], count: scenes.count)
        for segment in spoken.sorted(by: { $0.start < $1.start }) {
            let text = segment.text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty else { continue }
            let midpoint = (segment.start + segment.end) / 2
            let index = scenes.lastIndex(where: { $0.start <= midpoint }) ?? 0
            phrasesByScene[index].append(text)
        }

        return scenes.enumerated().map { index, scene in
            let number = index + 1
            if !phrasesByScene[index].isEmpty {
                let text = phrasesByScene[index].joined(separator: " ")
                return GuideStep(number: number, time: scene.screenshotTime, text: text, source: .spoken)
            }

            let lines = index < screenText.count ? screenText[index] : []
            let previous: Set<String> = index > 0 && index - 1 < screenText.count
                ? Set(screenText[index - 1].map(normalize))
                : []
            let fresh = lines.filter { !previous.contains(normalize($0)) }.prefix(maxScreenLines)
            if !fresh.isEmpty {
                let prefix = index == 0 ? "On screen: " : "New on screen: "
                let text = prefix + fresh.joined(separator: "; ")
                return GuideStep(number: number, time: scene.screenshotTime, text: text, source: .screenText)
            }

            return GuideStep(number: number, time: scene.screenshotTime, text: "", source: .none)
        }
    }

    private static func normalize(_ line: String) -> String {
        line.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
