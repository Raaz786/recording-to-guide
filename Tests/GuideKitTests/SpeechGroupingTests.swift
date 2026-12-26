import Testing
@testable import GuideKit

@Suite struct SpeechGroupingTests {
    private func word(_ text: String, _ start: Double, _ end: Double) -> SpokenSegment {
        SpokenSegment(start: start, end: end, text: text)
    }

    @Test func noWordsGiveNoPhrases() {
        #expect(SpeechGrouping.phrases(from: []).isEmpty)
    }

    @Test func wordsCloseTogetherFormOnePhrase() {
        let phrases = SpeechGrouping.phrases(from: [
            word("Open", 0.0, 0.3), word("the", 0.35, 0.5), word("menu", 0.55, 0.9),
        ])
        #expect(phrases == [SpokenSegment(start: 0.0, end: 0.9, text: "Open the menu")])
    }

    @Test func aLongPauseStartsANewPhrase() {
        let phrases = SpeechGrouping.phrases(from: [
            word("Open", 0.0, 0.3), word("settings", 0.35, 0.9),
            word("click", 2.5, 2.8), word("save", 2.85, 3.2),
        ])
        #expect(phrases == [
            SpokenSegment(start: 0.0, end: 0.9, text: "Open settings"),
            SpokenSegment(start: 2.5, end: 3.2, text: "click save"),
        ])
    }

    @Test func sentencePunctuationEndsAPhrase() {
        let phrases = SpeechGrouping.phrases(from: [
            word("Open", 0.0, 0.3), word("settings.", 0.35, 0.9),
            word("Click", 1.0, 1.3), word("save.", 1.35, 1.7),
        ])
        #expect(phrases == [
            SpokenSegment(start: 0.0, end: 0.9, text: "Open settings."),
            SpokenSegment(start: 1.0, end: 1.7, text: "Click save."),
        ])
    }
}
