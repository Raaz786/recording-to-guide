import Testing
@testable import GuideKit

@Suite struct StepBuilderTests {
    private let scenes = [
        Scene(start: 0, end: 1.5, screenshotTime: 1.5),
        Scene(start: 2.0, end: 3.5, screenshotTime: 3.5),
    ]

    @Test func spokenWordsBecomeTheTextOfTheSceneTheyWereSpokenOver() {
        let steps = StepBuilder.build(
            scenes: scenes,
            spoken: [
                SpokenSegment(start: 0.2, end: 1.0, text: "Open settings."),
                SpokenSegment(start: 2.5, end: 3.0, text: "Click save."),
            ],
            screenText: [[], []]
        )
        #expect(steps == [
            GuideStep(number: 1, time: 1.5, text: "Open settings.", source: .spoken),
            GuideStep(number: 2, time: 3.5, text: "Click save.", source: .spoken),
        ])
    }

    @Test func wordsSpokenDuringATransitionBelongToTheEarlierScene() {
        let steps = StepBuilder.build(
            scenes: scenes,
            spoken: [SpokenSegment(start: 1.6, end: 1.9, text: "Now wait.")],
            screenText: [[], []]
        )
        #expect(steps[0].text == "Now wait.")
        #expect(steps[1].source == .none)
    }

    @Test func severalPhrasesOverOneSceneAreJoined() {
        let steps = StepBuilder.build(
            scenes: scenes,
            spoken: [
                SpokenSegment(start: 0.1, end: 0.5, text: "First,"),
                SpokenSegment(start: 0.6, end: 1.2, text: "open settings."),
            ],
            screenText: [[], []]
        )
        #expect(steps[0].text == "First, open settings.")
    }

    @Test func aSilentSceneUsesTextThatIsNewOnScreen() {
        let steps = StepBuilder.build(
            scenes: scenes,
            spoken: [],
            screenText: [["Home", "Files"], ["Home", "files", "Settings", "Save"]]
        )
        #expect(steps == [
            GuideStep(number: 1, time: 1.5, text: "On screen: Home; Files", source: .screenText),
            GuideStep(number: 2, time: 3.5, text: "New on screen: Settings; Save", source: .screenText),
        ])
    }

    @Test func screenTextIsLimitedToAFewLines() {
        let steps = StepBuilder.build(
            scenes: [scenes[0]],
            spoken: [],
            screenText: [["One", "Two", "Three", "Four", "Five"]],
            maxScreenLines: 2
        )
        #expect(steps[0].text == "On screen: One; Two")
    }

    @Test func aSceneWithNothingToSayGetsEmptyText() {
        let steps = StepBuilder.build(scenes: [scenes[0]], spoken: [], screenText: [[]])
        #expect(steps == [GuideStep(number: 1, time: 1.5, text: "", source: .none)])
    }
}
