import Foundation
import Testing
@testable import GuideKit

@Suite struct GuideEditingTests {
    private let result = GuideResult(
        guide: Guide(title: "Export a report", steps: [
            GuideStep(number: 1, time: 1.5, text: "Open settings.", source: .spoken),
            GuideStep(number: 2, time: 3.5, text: "Scroll down.", source: .screenText),
            GuideStep(number: 3, time: 5.5, text: "Press save.", source: .none),
        ], notes: ["A note."]),
        images: [
            "step-01.png": Data([1]),
            "step-02.png": Data([2]),
            "step-03.png": Data([3]),
        ]
    )

    @Test func anUneditedGuideIsUnchanged() {
        let renumbered = result.renumbered()
        #expect(renumbered.guide == result.guide)
        #expect(renumbered.images == result.images)
    }

    @Test func afterDeletingAStepTheRestAreNumberedInOrder() {
        var edited = result
        edited.guide.steps.remove(at: 1)

        let renumbered = edited.renumbered()

        #expect(renumbered.guide.steps == [
            GuideStep(number: 1, time: 1.5, text: "Open settings.", source: .spoken),
            GuideStep(number: 2, time: 5.5, text: "Press save.", source: .none),
        ])
        #expect(renumbered.images == [
            "step-01.png": Data([1]),
            "step-02.png": Data([3]),
        ])
    }

    @Test func titleAndNotesAreKept() {
        var edited = result
        edited.guide.title = "A new title"
        edited.guide.steps.removeFirst()

        let renumbered = edited.renumbered()

        #expect(renumbered.guide.title == "A new title")
        #expect(renumbered.guide.notes == ["A note."])
    }
}
