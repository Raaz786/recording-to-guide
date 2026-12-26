import Testing
@testable import GuideKit

@Suite struct SceneDetectorTests {
    /// One flat frame per value, 0.5 s apart.
    private func frames(_ values: [UInt8]) -> [FrameSignature] {
        values.enumerated().map { index, value in
            FrameSignature(time: Double(index) * 0.5, pixels: [UInt8](repeating: value, count: 100))
        }
    }

    private let detector = SceneDetector()

    @Test func noFramesGiveNoScenes() {
        #expect(detector.scenes(from: []).isEmpty)
    }

    @Test func aStaticRecordingIsOneScene() {
        let scenes = detector.scenes(from: frames([0, 0, 0, 0, 0, 0, 0, 0]))
        #expect(scenes == [Scene(start: 0, end: 3.5, screenshotTime: 3.5)])
    }

    @Test func eachSettledScreenIsAScene() {
        let scenes = detector.scenes(from: frames([0, 0, 0, 0, 200, 200, 200, 200]))
        #expect(scenes == [
            Scene(start: 0, end: 1.5, screenshotTime: 1.5),
            Scene(start: 2.0, end: 3.5, screenshotTime: 3.5),
        ])
    }

    @Test func framesInTheMiddleOfATransitionAreSkipped() {
        let scenes = detector.scenes(from: frames([0, 0, 0, 0, 50, 100, 150, 200, 200, 200, 200]))
        #expect(scenes == [
            Scene(start: 0, end: 1.5, screenshotTime: 1.5),
            Scene(start: 3.5, end: 5.0, screenshotTime: 5.0),
        ])
    }

    @Test func aFlickerBackToTheSameScreenExtendsTheScene() {
        let scenes = detector.scenes(from: frames([0, 0, 0, 0, 200, 0, 0, 0, 0]))
        #expect(scenes == [Scene(start: 0, end: 4.0, screenshotTime: 4.0)])
    }

    @Test func aTinyChangeDoesNotStartANewScene() {
        var input = frames([0, 0, 0, 0, 0, 0, 0, 0])
        for index in 4..<8 {
            var pixels = input[index].pixels
            pixels[0] = 255
            input[index] = FrameSignature(time: input[index].time, pixels: pixels)
        }
        let scenes = detector.scenes(from: input)
        #expect(scenes == [Scene(start: 0, end: 3.5, screenshotTime: 3.5)])
    }

    @Test func theFinalScreenIsKeptEvenIfTheRecordingEndsQuickly() {
        let scenes = detector.scenes(from: frames([0, 0, 0, 0, 200]))
        #expect(scenes == [
            Scene(start: 0, end: 1.5, screenshotTime: 1.5),
            Scene(start: 2.0, end: 2.0, screenshotTime: 2.0),
        ])
    }
}
