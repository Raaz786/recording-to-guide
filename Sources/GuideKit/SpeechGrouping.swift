import Foundation

/// Joins timed words into timed phrases.
public enum SpeechGrouping {
    /// A phrase ends after sentence punctuation, or before a pause longer than `maxGap` seconds.
    public static func phrases(from words: [SpokenSegment], maxGap: Double = 0.8) -> [SpokenSegment] {
        var phrases: [SpokenSegment] = []
        var current: [SpokenSegment] = []

        func finishPhrase() {
            guard let first = current.first, let last = current.last else { return }
            let text = current.map(\.text).joined(separator: " ")
            phrases.append(SpokenSegment(start: first.start, end: last.end, text: text))
            current = []
        }

        for word in words {
            if let last = current.last, word.start - last.end > maxGap {
                finishPhrase()
            }
            current.append(word)
            if let final = word.text.last, ".?!".contains(final) {
                finishPhrase()
            }
        }
        finishPhrase()
        return phrases
    }
}
