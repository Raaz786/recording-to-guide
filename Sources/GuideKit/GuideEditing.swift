import Foundation

extension GuideResult {
    /// The guide with its steps numbered 1, 2, 3 in their current order, and each image renamed to match.
    /// Images of steps that are no longer in the guide are dropped.
    ///
    /// While a guide is being edited, steps keep the numbers they were created with, so each step and its
    /// image stay easy to track. Call this once, before exporting.
    public func renumbered() -> GuideResult {
        var steps: [GuideStep] = []
        var images: [String: Data] = [:]
        for (index, step) in guide.steps.enumerated() {
            let renumbered = GuideStep(number: index + 1, time: step.time, text: step.text, source: step.source)
            steps.append(renumbered)
            images[renumbered.imageName] = self.images[step.imageName]
        }
        return GuideResult(guide: Guide(title: guide.title, steps: steps, notes: guide.notes), images: images)
    }
}
