import Testing
@testable import GuideKit

@Suite struct ScreenTextReaderTests {
    @Test func readsLargeTextFromAnImage() throws {
        let image = TestVideo.image(for: .init(text: "Open Settings", grey: 0.95))
        #expect(try ScreenTextReader.lines(in: image) == ["Open Settings"])
    }

    @Test func aBlankImageHasNoText() throws {
        let image = TestVideo.image(for: .init(text: "", grey: 0.95))
        #expect(try ScreenTextReader.lines(in: image).isEmpty)
    }
}
