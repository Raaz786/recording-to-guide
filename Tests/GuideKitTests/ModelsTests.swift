import Testing
@testable import GuideKit

@Suite struct ModelsTests {
    @Test func identicalFramesDoNotDiffer() {
        let a = FrameSignature(time: 0, pixels: [10, 20, 30, 40])
        #expect(a.difference(from: a) == 0)
    }

    @Test func differenceIsTheShareOfChangedPixels() {
        let a = FrameSignature(time: 0, pixels: [0, 0, 0, 0])
        let b = FrameSignature(time: 0.5, pixels: [0, 200, 0, 200])
        #expect(a.difference(from: b) == 0.5)
    }

    @Test func smallBrightnessChangesAreIgnored() {
        let a = FrameSignature(time: 0, pixels: [100, 100])
        let b = FrameSignature(time: 0.5, pixels: [110, 116])
        #expect(a.difference(from: b) == 0)
    }

    @Test func framesOfDifferentSizesCountAsFullyDifferent() {
        let a = FrameSignature(time: 0, pixels: [1, 2])
        let b = FrameSignature(time: 0.5, pixels: [1, 2, 3])
        #expect(a.difference(from: b) == 1)
    }

    @Test func stepImageNamesAreZeroPadded() {
        let step = GuideStep(number: 3, time: 1, text: "Save", source: .spoken)
        #expect(step.imageName == "step-03.png")
    }
}
