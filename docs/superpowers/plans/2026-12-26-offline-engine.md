# Offline Engine (Milestone 1) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A Swift library (`GuideKit`) and a Terminal command (`rtg`) that turn a screen recording into a Markdown or HTML guide, fully offline.

**Architecture:** One Swift package. `GuideKit` holds small single-purpose units: frame sampling, scene detection, on-screen text reading, transcription, step building, export, and a pipeline that runs them in order. `rtg` is a thin argument parser around the pipeline. The pure units (`SceneDetector`, `StepBuilder`, `SpeechGrouping`) take plain values and are unit-tested with synthetic input; the units that touch video are tested against a short recording generated inside the tests.

**Tech Stack:** Swift 6.1 toolchain in Swift 5 language mode (tools version 5.9), Swift Package Manager, AVFoundation, Vision, Speech, ImageIO, Swift Testing (`import Testing`). No third-party packages. Builds with the Command Line Tools only; XCTest is not available there, so tests use Swift Testing.

**Spec:** `docs/superpowers/specs/2026-12-26-recording-to-guide-design.md`

**Conventions**

- Run every command from the repository root.
- Each code block below is preceded by a `<!-- file: path -->` comment naming the file it belongs to. The block is the complete file.
- Personal recordings live in `private/`, which Git ignores. Never add them.
- Commit messages end with the `Co-Authored-By` trailer used in the existing history.

## File structure

| File | Responsibility |
|---|---|
| `Package.swift` | Package definition: `GuideKit`, `rtg`, `GuideKitTests` |
| `Sources/GuideKit/Models.swift` | Value types: `FrameSignature`, `Scene`, `SpokenSegment`, `GuideStep`, `Guide`, `GuideError` |
| `Sources/GuideKit/SceneDetector.swift` | Thumbnails in, scenes out. Pure. |
| `Sources/GuideKit/StepBuilder.swift` | Scenes + speech + screen text in, steps out. Pure. |
| `Sources/GuideKit/SpeechGrouping.swift` | Timed words in, timed phrases out. Pure. |
| `Sources/GuideKit/ImageCoding.swift` | Scale an image, encode it as PNG |
| `Sources/GuideKit/GuideExporter.swift` | Guide to Markdown or HTML, and write to disk |
| `Sources/GuideKit/FrameSampler.swift` | Read thumbnails and full-size frames from the video |
| `Sources/GuideKit/ScreenTextReader.swift` | Text lines in one image |
| `Sources/GuideKit/Transcriber.swift` | `Transcriber` protocol and `AppleSpeechTranscriber` |
| `Sources/GuideKit/GuidePipeline.swift` | Runs the units in order |
| `Sources/rtg/main.swift` | Command-line arguments, calls the pipeline |
| `Sources/rtg/Info.plist` | Speech-recognition usage text, embedded in the `rtg` binary |
| `Tests/GuideKitTests/*.swift` | One test file per unit, plus `TestVideo.swift` (generates a recording) |

---

### Task 1: Package scaffold and models

**Files:**
- Create: `Package.swift`
- Create: `Sources/GuideKit/Models.swift`
- Test: `Tests/GuideKitTests/ModelsTests.swift`

- [ ] **Step 1: Create the package definition**

The `rtg` target is added in Task 10, so the package builds at every task in between.

<!-- file: Package.swift -->
```swift
// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "RecordingToGuide",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "GuideKit", targets: ["GuideKit"]),
    ],
    targets: [
        .target(name: "GuideKit"),
        .testTarget(name: "GuideKitTests", dependencies: ["GuideKit"]),
    ]
)
```

- [ ] **Step 2: Write the failing test**

<!-- file: Tests/GuideKitTests/ModelsTests.swift -->
```swift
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
```

- [ ] **Step 3: Run the test to verify it fails**

Run: `swift test --filter ModelsTests`
Expected: build failure, "cannot find 'FrameSignature' in scope".

- [ ] **Step 4: Write the models**

<!-- file: Sources/GuideKit/Models.swift -->
```swift
import Foundation

/// A small greyscale thumbnail of one video frame, used only to compare frames.
public struct FrameSignature: Equatable, Sendable {
    public let time: Double
    public let pixels: [UInt8]

    public init(time: Double, pixels: [UInt8]) {
        self.time = time
        self.pixels = pixels
    }

    /// Share of pixels (0 to 1) whose brightness differs by more than `tolerance` out of 255.
    public func difference(from other: FrameSignature, tolerance: Int = 16) -> Double {
        guard pixels.count == other.pixels.count, !pixels.isEmpty else { return 1 }
        var changed = 0
        for index in pixels.indices where abs(Int(pixels[index]) - Int(other.pixels[index])) > tolerance {
            changed += 1
        }
        return Double(changed) / Double(pixels.count)
    }
}

/// A stretch of the recording where the screen stays the same.
public struct Scene: Equatable, Sendable {
    public let start: Double
    public let end: Double
    /// When to take the screenshot: the screen has settled by then.
    public let screenshotTime: Double

    public init(start: Double, end: Double, screenshotTime: Double) {
        self.start = start
        self.end = end
        self.screenshotTime = screenshotTime
    }
}

/// Words spoken between two times in the recording.
public struct SpokenSegment: Equatable, Sendable {
    public let start: Double
    public let end: Double
    public let text: String

    public init(start: Double, end: Double, text: String) {
        self.start = start
        self.end = end
        self.text = text
    }
}

/// Where a step's text came from.
public enum StepTextSource: String, Sendable {
    case spoken
    case screenText
    case none
}

public struct GuideStep: Equatable, Sendable, Identifiable {
    public let number: Int
    public let time: Double
    public var text: String
    public let source: StepTextSource

    public init(number: Int, time: Double, text: String, source: StepTextSource) {
        self.number = number
        self.time = time
        self.text = text
        self.source = source
    }

    public var id: Int { number }
    public var imageName: String { Self.imageName(for: number) }

    public static func imageName(for number: Int) -> String {
        String(format: "step-%02d.png", number)
    }
}

public struct Guide: Equatable, Sendable {
    public var title: String
    public var steps: [GuideStep]
    /// Things the user should know about how the guide was made, such as "narration was skipped".
    public var notes: [String]

    public init(title: String, steps: [GuideStep], notes: [String] = []) {
        self.title = title
        self.steps = steps
        self.notes = notes
    }
}

public enum GuideError: Error, LocalizedError, Equatable {
    case notAVideo(String)
    case imageEncodingFailed

    public var errorDescription: String? {
        switch self {
        case .notAVideo(let name): return "\(name) is not a video this Mac can read."
        case .imageEncodingFailed: return "A screenshot could not be saved."
        }
    }
}
```

- [ ] **Step 5: Run the test to verify it passes**

Run: `swift test --filter ModelsTests`
Expected: 5 tests pass.

- [ ] **Step 6: Commit**

```bash
git add Package.swift Sources Tests
git commit -m "Add package scaffold and models"
```

---

### Task 2: SceneDetector

**Files:**
- Create: `Sources/GuideKit/SceneDetector.swift`
- Test: `Tests/GuideKitTests/SceneDetectorTests.swift`

- [ ] **Step 1: Write the failing test**

Frames are 100 pixels, sampled every 0.5 s. One changed pixel is a difference of 0.01.

<!-- file: Tests/GuideKitTests/SceneDetectorTests.swift -->
```swift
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
```

- [ ] **Step 2: Run the test to verify it fails**

Run: `swift test --filter SceneDetectorTests`
Expected: build failure, "cannot find 'SceneDetector' in scope".

- [ ] **Step 3: Write the detector**

<!-- file: Sources/GuideKit/SceneDetector.swift -->
```swift
import Foundation

/// Splits a recording into scenes: stretches where the screen is stable.
public struct SceneDetector: Sendable {
    /// Two consecutive frames that differ by more than this are a change.
    public var changeThreshold = 0.004
    /// A settled screen must differ from the last kept scene by more than this to become a new scene.
    public var sceneThreshold = 0.01
    /// A screen must hold still this long (seconds) to count as settled.
    public var minSceneDuration = 1.0

    public init() {}

    public func scenes(from frames: [FrameSignature]) -> [Scene] {
        guard let first = frames.first else { return [] }

        // Split the frames into runs. A changed frame starts a new run.
        var runs: [[FrameSignature]] = [[first]]
        for (previous, frame) in zip(frames, frames.dropFirst()) {
            if frame.difference(from: previous) > changeThreshold {
                runs.append([frame])
            } else {
                runs[runs.count - 1].append(frame)
            }
        }

        var scenes: [Scene] = []
        var anchor: FrameSignature?  // the settled frame of the last kept scene
        for (index, run) in runs.enumerated() {
            let start = run[0]
            let settled = run[run.count - 1]
            let isStable = settled.time - start.time >= minSceneDuration - 1e-9
            let isLast = index == runs.count - 1
            guard isStable || isLast else { continue }

            if let anchor, settled.difference(from: anchor) <= sceneThreshold, let last = scenes.popLast() {
                // Same screen as before: extend the scene instead of adding one.
                scenes.append(Scene(start: last.start, end: settled.time, screenshotTime: settled.time))
                continue
            }
            scenes.append(Scene(start: start.time, end: settled.time, screenshotTime: settled.time))
            anchor = settled
        }
        return scenes
    }
}
```

- [ ] **Step 4: Run the test to verify it passes**

Run: `swift test --filter SceneDetectorTests`
Expected: 7 tests pass.

- [ ] **Step 5: Commit**

```bash
git add Sources/GuideKit/SceneDetector.swift Tests/GuideKitTests/SceneDetectorTests.swift
git commit -m "Add scene detection"
```

---

### Task 3: StepBuilder

**Files:**
- Create: `Sources/GuideKit/StepBuilder.swift`
- Test: `Tests/GuideKitTests/StepBuilderTests.swift`

- [ ] **Step 1: Write the failing test**

<!-- file: Tests/GuideKitTests/StepBuilderTests.swift -->
```swift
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
```

- [ ] **Step 2: Run the test to verify it fails**

Run: `swift test --filter StepBuilderTests`
Expected: build failure, "cannot find 'StepBuilder' in scope".

- [ ] **Step 3: Write the builder**

<!-- file: Sources/GuideKit/StepBuilder.swift -->
```swift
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
```

- [ ] **Step 4: Run the test to verify it passes**

Run: `swift test --filter StepBuilderTests`
Expected: 6 tests pass.

- [ ] **Step 5: Commit**

```bash
git add Sources/GuideKit/StepBuilder.swift Tests/GuideKitTests/StepBuilderTests.swift
git commit -m "Add step building"
```

---

### Task 4: SpeechGrouping

**Files:**
- Create: `Sources/GuideKit/SpeechGrouping.swift`
- Test: `Tests/GuideKitTests/SpeechGroupingTests.swift`

- [ ] **Step 1: Write the failing test**

<!-- file: Tests/GuideKitTests/SpeechGroupingTests.swift -->
```swift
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
```

- [ ] **Step 2: Run the test to verify it fails**

Run: `swift test --filter SpeechGroupingTests`
Expected: build failure, "cannot find 'SpeechGrouping' in scope".

- [ ] **Step 3: Write the grouping**

<!-- file: Sources/GuideKit/SpeechGrouping.swift -->
```swift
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
```

- [ ] **Step 4: Run the test to verify it passes**

Run: `swift test --filter SpeechGroupingTests`
Expected: 4 tests pass.

- [ ] **Step 5: Commit**

```bash
git add Sources/GuideKit/SpeechGrouping.swift Tests/GuideKitTests/SpeechGroupingTests.swift
git commit -m "Add grouping of spoken words into phrases"
```

---

### Task 5: ImageCoding and GuideExporter

**Files:**
- Create: `Sources/GuideKit/ImageCoding.swift`
- Create: `Sources/GuideKit/GuideExporter.swift`
- Test: `Tests/GuideKitTests/GuideExporterTests.swift`

- [ ] **Step 1: Write the failing test**

<!-- file: Tests/GuideKitTests/GuideExporterTests.swift -->
```swift
import CoreGraphics
import Foundation
import Testing
@testable import GuideKit

@Suite struct GuideExporterTests {
    private let guide = Guide(title: "Export a <report>", steps: [
        GuideStep(number: 1, time: 1.5, text: "Open Settings & pick Export.", source: .spoken),
        GuideStep(number: 2, time: 3.5, text: "", source: .none),
    ])

    private let images = ["step-01.png": Data([1, 2, 3]), "step-02.png": Data([4, 5, 6])]

    private func temporaryFolder() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("rtg-export-\(UUID().uuidString)")
    }

    @Test func markdownListsEachStepWithItsImage() {
        let expected = """
        # Export a <report>

        ## Step 1

        Open Settings & pick Export.

        ![Step 1](images/step-01.png)

        ## Step 2

        _Describe this step._

        ![Step 2](images/step-02.png)

        """
        #expect(GuideExporter.markdown(for: guide) == expected)
    }

    @Test func htmlEscapesTextAndEmbedsImages() {
        let html = GuideExporter.html(for: guide, images: images)
        #expect(html.contains("<h1>Export a &lt;report&gt;</h1>"))
        #expect(html.contains("<p>Open Settings &amp; pick Export.</p>"))
        #expect(html.contains("<p><em>Describe this step.</em></p>"))
        #expect(html.contains("src=\"data:image/png;base64,AQID\""))
    }

    @Test func writingMarkdownCreatesTheGuideAndAnImagesFolder() throws {
        let folder = temporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = try GuideExporter.write(guide: guide, images: images, to: folder, format: .markdown)
        #expect(file.lastPathComponent == "guide.md")
        #expect(try String(contentsOf: file, encoding: .utf8).hasPrefix("# Export a <report>"))
        #expect(try Data(contentsOf: folder.appendingPathComponent("images/step-01.png")) == Data([1, 2, 3]))
        #expect(try Data(contentsOf: folder.appendingPathComponent("images/step-02.png")) == Data([4, 5, 6]))
    }

    @Test func writingHTMLCreatesOneFile() throws {
        let folder = temporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = try GuideExporter.write(guide: guide, images: images, to: folder, format: .html)
        #expect(file.lastPathComponent == "guide.html")
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path) == ["guide.html"])
    }

    @Test func imagesWiderThanTheLimitAreScaledDownAndEncodedAsPNG() throws {
        let context = CGContext(
            data: nil, width: 400, height: 200, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        )!
        let image = context.makeImage()!
        let scaled = ImageCoding.scaled(image, maxWidth: 100)
        #expect(scaled.width == 100)
        #expect(scaled.height == 50)
        #expect(ImageCoding.scaled(image, maxWidth: 800).width == 400)
        let png = try ImageCoding.png(scaled)
        #expect(png.prefix(4) == Data([0x89, 0x50, 0x4E, 0x47]))
    }
}
```

- [ ] **Step 2: Run the test to verify it fails**

Run: `swift test --filter GuideExporterTests`
Expected: build failure, "cannot find 'GuideExporter' in scope".

- [ ] **Step 3: Write the image helpers**

<!-- file: Sources/GuideKit/ImageCoding.swift -->
```swift
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Scaling and PNG encoding for screenshots.
public enum ImageCoding {
    /// The image, scaled down so it is at most `maxWidth` pixels wide. Smaller images are returned unchanged.
    public static func scaled(_ image: CGImage, maxWidth: Int) -> CGImage {
        guard image.width > maxWidth else { return image }
        let height = Int((Double(image.height) * Double(maxWidth) / Double(image.width)).rounded())
        guard let context = CGContext(
            data: nil, width: maxWidth, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ) else { return image }
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: 0, y: 0, width: maxWidth, height: height))
        return context.makeImage() ?? image
    }

    public static func png(_ image: CGImage) throws -> Data {
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil) else {
            throw GuideError.imageEncodingFailed
        }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else { throw GuideError.imageEncodingFailed }
        return data as Data
    }
}
```

- [ ] **Step 4: Write the exporter**

<!-- file: Sources/GuideKit/GuideExporter.swift -->
```swift
import Foundation

public enum GuideFormat: String, Sendable, CaseIterable {
    case markdown = "md"
    case html
}

/// Renders a guide as Markdown or HTML and writes it to disk.
public enum GuideExporter {
    /// Shown for a step that has no text yet.
    public static let placeholder = "Describe this step."

    public static func markdown(for guide: Guide) -> String {
        var lines = ["# \(guide.title)", ""]
        for step in guide.steps {
            lines += [
                "## Step \(step.number)", "",
                step.text.isEmpty ? "_\(placeholder)_" : step.text, "",
                "![Step \(step.number)](images/\(step.imageName))", "",
            ]
        }
        return lines.joined(separator: "\n")
    }

    /// One self-contained page. `images` maps each step's image name to its PNG data.
    public static func html(for guide: Guide, images: [String: Data]) -> String {
        var body = "<h1>\(escape(guide.title))</h1>\n"
        for step in guide.steps {
            let text = step.text.isEmpty ? "<em>\(placeholder)</em>" : escape(step.text)
            body += "<section>\n<h2>Step \(step.number)</h2>\n<p>\(text)</p>\n"
            if let data = images[step.imageName] {
                body += "<img alt=\"Step \(step.number)\" src=\"data:image/png;base64,\(data.base64EncodedString())\">\n"
            }
            body += "</section>\n"
        }
        return """
        <!doctype html>
        <html lang="en">
        <head>
        <meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <title>\(escape(guide.title))</title>
        <style>
        body { font: 16px/1.5 -apple-system, system-ui, sans-serif; max-width: 860px; margin: 40px auto; padding: 0 16px; color: #1d1d1f; background: #ffffff; }
        h2 { margin-top: 40px; }
        img { max-width: 100%; border: 1px solid #d2d2d7; border-radius: 8px; }
        @media (prefers-color-scheme: dark) {
          body { color: #f5f5f7; background: #1d1d1f; }
          img { border-color: #424245; }
        }
        </style>
        </head>
        <body>
        \(body)</body>
        </html>

        """
    }

    /// Writes the guide into `folder`, creating it if needed, and returns the main file.
    /// Markdown: `guide.md` plus `images/`. HTML: `guide.html` only.
    @discardableResult
    public static func write(guide: Guide, images: [String: Data], to folder: URL, format: GuideFormat) throws -> URL {
        let files = FileManager.default
        try files.createDirectory(at: folder, withIntermediateDirectories: true)
        switch format {
        case .markdown:
            let imagesFolder = folder.appendingPathComponent("images")
            try files.createDirectory(at: imagesFolder, withIntermediateDirectories: true)
            for step in guide.steps {
                if let data = images[step.imageName] {
                    try data.write(to: imagesFolder.appendingPathComponent(step.imageName))
                }
            }
            let file = folder.appendingPathComponent("guide.md")
            try markdown(for: guide).write(to: file, atomically: true, encoding: .utf8)
            return file
        case .html:
            let file = folder.appendingPathComponent("guide.html")
            try html(for: guide, images: images).write(to: file, atomically: true, encoding: .utf8)
            return file
        }
    }

    private static func escape(_ text: String) -> String {
        text.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
    }
}
```

- [ ] **Step 5: Run the test to verify it passes**

Run: `swift test --filter GuideExporterTests`
Expected: 5 tests pass.

- [ ] **Step 6: Commit**

```bash
git add Sources/GuideKit/ImageCoding.swift Sources/GuideKit/GuideExporter.swift Tests/GuideKitTests/GuideExporterTests.swift
git commit -m "Add Markdown and HTML export"
```

---

### Task 6: FrameSampler

**Files:**
- Create: `Tests/GuideKitTests/TestVideo.swift`
- Create: `Sources/GuideKit/FrameSampler.swift`
- Test: `Tests/GuideKitTests/FrameSamplerTests.swift`

- [ ] **Step 1: Write the test-recording generator**

Tests need a real video. This helper writes one: each "screen" is a flat grey background with one line of large text, held for two seconds.

<!-- file: Tests/GuideKitTests/TestVideo.swift -->
```swift
import AVFoundation
import CoreGraphics
import CoreText
import Foundation

/// Generates a short screen-recording-like video for tests.
enum TestVideo {
    struct Screen {
        let text: String
        /// Background brightness, 0 (black) to 1 (white).
        let grey: CGFloat
    }

    static let width = 640
    static let height = 400

    /// Writes a `.mov` to the temporary folder and returns its URL. The caller deletes it.
    static func make(screens: [Screen], secondsPerScreen: Double = 2, fps: Int32 = 10) async throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("rtg-test-\(UUID().uuidString).mov")
        let writer = try AVAssetWriter(outputURL: url, fileType: .mov)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: width,
            AVVideoHeightKey: height,
        ])
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: width,
            kCVPixelBufferHeightKey as String: height,
        ])
        writer.add(input)
        guard writer.startWriting() else { throw writer.error ?? CocoaError(.fileWriteUnknown) }
        writer.startSession(atSourceTime: .zero)

        var frame: Int64 = 0
        for screen in screens {
            let buffer = try pixelBuffer(for: screen)
            for _ in 0..<Int(secondsPerScreen * Double(fps)) {
                while !input.isReadyForMoreMediaData {
                    try await Task.sleep(nanoseconds: 5_000_000)
                }
                adaptor.append(buffer, withPresentationTime: CMTime(value: frame, timescale: fps))
                frame += 1
            }
        }
        input.markAsFinished()
        await writer.finishWriting()
        guard writer.status == .completed else { throw writer.error ?? CocoaError(.fileWriteUnknown) }
        return url
    }

    /// The same picture a screen has in the video, as an image.
    static func image(for screen: Screen) -> CGImage {
        let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: bitmapInfo
        )!
        draw(screen, in: context)
        return context.makeImage()!
    }

    private static let bitmapInfo = CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue

    private static func draw(_ screen: Screen, in context: CGContext) {
        context.setFillColor(CGColor(gray: screen.grey, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let attributes: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): CTFontCreateWithName("Helvetica" as CFString, 48, nil),
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(gray: screen.grey > 0.5 ? 0 : 1, alpha: 1),
        ]
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: screen.text, attributes: attributes))
        context.textPosition = CGPoint(x: 40, y: height / 2)
        CTLineDraw(line, context)
    }

    private static func pixelBuffer(for screen: Screen) throws -> CVPixelBuffer {
        var created: CVPixelBuffer?
        let options = [
            kCVPixelBufferCGImageCompatibilityKey: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey: true,
        ] as CFDictionary
        CVPixelBufferCreate(kCFAllocatorDefault, width, height, kCVPixelFormatType_32BGRA, options, &created)
        guard let buffer = created else { throw CocoaError(.fileWriteUnknown) }
        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
        guard let context = CGContext(
            data: CVPixelBufferGetBaseAddress(buffer), width: width, height: height, bitsPerComponent: 8,
            bytesPerRow: CVPixelBufferGetBytesPerRow(buffer),
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: bitmapInfo
        ) else { throw CocoaError(.fileWriteUnknown) }
        draw(screen, in: context)
        return buffer
    }
}
```

- [ ] **Step 2: Write the failing test**

<!-- file: Tests/GuideKitTests/FrameSamplerTests.swift -->
```swift
import Foundation
import Testing
@testable import GuideKit

@Suite struct FrameSamplerTests {
    private let screens = [
        TestVideo.Screen(text: "Open Settings", grey: 0.95),
        TestVideo.Screen(text: "Press Save", grey: 0.2),
    ]

    @Test func readsTheDuration() async throws {
        let url = try await TestVideo.make(screens: screens)
        defer { try? FileManager.default.removeItem(at: url) }
        let duration = try await FrameSampler(url: url).duration()
        #expect(abs(duration - 4.0) < 0.2)
    }

    @Test func samplesOneThumbnailPerInterval() async throws {
        let url = try await TestVideo.make(screens: screens)
        defer { try? FileManager.default.removeItem(at: url) }
        let frames = try await FrameSampler(url: url).signatures(interval: 0.5)
        #expect(frames.map(\.time) == [0, 0.5, 1.0, 1.5, 2.0, 2.5, 3.0, 3.5])
        #expect(frames.allSatisfy { $0.pixels.count == FrameSampler.signatureWidth * FrameSampler.signatureHeight })
        #expect(frames[0].difference(from: frames[1]) < 0.004)
        #expect(frames[3].difference(from: frames[4]) > 0.5)
    }

    @Test func extractsAFullSizeFrame() async throws {
        let url = try await TestVideo.make(screens: screens)
        defer { try? FileManager.default.removeItem(at: url) }
        let image = try await FrameSampler(url: url).image(at: 1.0)
        #expect(image.width == TestVideo.width)
        #expect(image.height == TestVideo.height)
    }

    @Test func rejectsAFileThatIsNotAVideo() async throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("rtg-test-\(UUID().uuidString).txt")
        try "not a video".write(to: url, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: url) }
        await #expect(throws: GuideError.notAVideo(url.lastPathComponent)) {
            _ = try await FrameSampler(url: url).duration()
        }
    }
}
```

- [ ] **Step 3: Run the test to verify it fails**

Run: `swift test --filter FrameSamplerTests`
Expected: build failure, "cannot find 'FrameSampler' in scope".

- [ ] **Step 4: Write the sampler**

Zero time tolerance matters: with a tolerance, the generator returns the nearest keyframe, and every sample inside one keyframe interval would look identical.

<!-- file: Sources/GuideKit/FrameSampler.swift -->
```swift
import AVFoundation
import CoreGraphics
import Foundation

/// Reads frames from a recording: small thumbnails for comparison, full-size frames for screenshots.
public struct FrameSampler {
    public static let signatureWidth = 96
    public static let signatureHeight = 60

    private let asset: AVURLAsset

    public init(url: URL) {
        asset = AVURLAsset(url: url)
    }

    /// Length of the recording in seconds. Throws `GuideError.notAVideo` if the file has no readable video.
    public func duration() async throws -> Double {
        let name = asset.url.lastPathComponent
        do {
            guard try await !asset.loadTracks(withMediaType: .video).isEmpty else {
                throw GuideError.notAVideo(name)
            }
            return try await asset.load(.duration).seconds
        } catch {
            throw GuideError.notAVideo(name)
        }
    }

    /// One thumbnail every `interval` seconds, in time order.
    public func signatures(interval: Double = 0.5) async throws -> [FrameSignature] {
        let duration = try await duration()
        let times = stride(from: 0, to: duration, by: interval).map {
            CMTime(seconds: $0, preferredTimescale: 600)
        }
        let generator = makeGenerator()
        generator.maximumSize = CGSize(width: Self.signatureWidth * 2, height: Self.signatureHeight * 2)

        var frames: [FrameSignature] = []
        for await result in generator.images(for: times) {
            guard let image = try? result.image else { continue }
            frames.append(FrameSignature(time: result.requestedTime.seconds, pixels: Self.greyscale(image)))
        }
        return frames.sorted { $0.time < $1.time }
    }

    /// The full-size frame at `time` seconds.
    public func image(at time: Double) async throws -> CGImage {
        try await makeGenerator().image(at: CMTime(seconds: time, preferredTimescale: 600)).image
    }

    private func makeGenerator() -> AVAssetImageGenerator {
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero
        return generator
    }

    /// The image squeezed to a fixed-size greyscale grid, row by row.
    static func greyscale(_ image: CGImage) -> [UInt8] {
        let width = signatureWidth
        let height = signatureHeight
        var pixels = [UInt8](repeating: 0, count: width * height)
        pixels.withUnsafeMutableBytes { buffer in
            guard let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
                space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue
            ) else { return }
            context.interpolationQuality = .low
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        }
        return pixels
    }
}
```

- [ ] **Step 5: Run the test to verify it passes**

Run: `swift test --filter FrameSamplerTests`
Expected: 4 tests pass.

- [ ] **Step 6: Commit**

```bash
git add Sources/GuideKit/FrameSampler.swift Tests/GuideKitTests/TestVideo.swift Tests/GuideKitTests/FrameSamplerTests.swift
git commit -m "Add frame sampling"
```

---

### Task 7: ScreenTextReader

**Files:**
- Create: `Sources/GuideKit/ScreenTextReader.swift`
- Test: `Tests/GuideKitTests/ScreenTextReaderTests.swift`

- [ ] **Step 1: Write the failing test**

<!-- file: Tests/GuideKitTests/ScreenTextReaderTests.swift -->
```swift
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
```

- [ ] **Step 2: Run the test to verify it fails**

Run: `swift test --filter ScreenTextReaderTests`
Expected: build failure, "cannot find 'ScreenTextReader' in scope".

- [ ] **Step 3: Write the reader**

<!-- file: Sources/GuideKit/ScreenTextReader.swift -->
```swift
import CoreGraphics
import Foundation
import Vision

/// Reads the text in a screenshot, on-device.
public enum ScreenTextReader {
    /// Text lines in the image, largest text first, without duplicates.
    public static func lines(in image: CGImage, minimumLength: Int = 3) throws -> [String] {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = false
        try VNImageRequestHandler(cgImage: image, options: [:]).perform([request])

        let observations = (request.results ?? []).sorted { $0.boundingBox.height > $1.boundingBox.height }
        var seen = Set<String>()
        var lines: [String] = []
        for observation in observations {
            guard let candidate = observation.topCandidates(1).first else { continue }
            let text = candidate.string.trimmingCharacters(in: .whitespacesAndNewlines)
            guard text.count >= minimumLength, seen.insert(text.lowercased()).inserted else { continue }
            lines.append(text)
        }
        return lines
    }
}
```

- [ ] **Step 4: Run the test to verify it passes**

Run: `swift test --filter ScreenTextReaderTests`
Expected: 2 tests pass.

- [ ] **Step 5: Commit**

```bash
git add Sources/GuideKit/ScreenTextReader.swift Tests/GuideKitTests/ScreenTextReaderTests.swift
git commit -m "Add on-screen text reading"
```

---

### Task 8: Transcriber

**Files:**
- Create: `Sources/GuideKit/Transcriber.swift`

Apple's speech recognition needs the user's permission and a real voice, so `AppleSpeechTranscriber` has no automated test. It is checked by hand in Task 11. Everything that uses it goes through the `Transcriber` protocol, which Task 9 tests with a stub.

- [ ] **Step 1: Write the protocol and the Apple implementation**

The audio is first exported to a temporary `.m4a`, because the speech API reads audio files, not video containers.

<!-- file: Sources/GuideKit/Transcriber.swift -->
```swift
import AVFoundation
import Foundation
import Speech

/// Turns the narration of a recording into timed phrases.
public protocol Transcriber: Sendable {
    /// Phrases spoken in the recording, in time order. Empty when nothing was said.
    func transcribe(url: URL) async throws -> [SpokenSegment]
}

public enum TranscriptionError: Error, LocalizedError, Equatable {
    case noAudioTrack
    case notAuthorized
    case localeUnsupported(String)
    case audioExportFailed

    public var errorDescription: String? {
        switch self {
        case .noAudioTrack:
            return "the recording has no audio track."
        case .notAuthorized:
            return "speech recognition is not allowed. Turn it on in System Settings > Privacy & Security > Speech Recognition."
        case .localeUnsupported(let identifier):
            return "on-device speech recognition is not available for \(identifier)."
        case .audioExportFailed:
            return "the audio could not be read from the recording."
        }
    }
}

/// Transcribes with Apple's on-device speech recognition. Nothing leaves the Mac.
public struct AppleSpeechTranscriber: Transcriber {
    public let locale: Locale

    public init(locale: Locale = Locale(identifier: "en-US")) {
        self.locale = locale
    }

    public func transcribe(url: URL) async throws -> [SpokenSegment] {
        let asset = AVURLAsset(url: url)
        guard try await !asset.loadTracks(withMediaType: .audio).isEmpty else {
            throw TranscriptionError.noAudioTrack
        }
        guard let recognizer = SFSpeechRecognizer(locale: locale), recognizer.supportsOnDeviceRecognition else {
            throw TranscriptionError.localeUnsupported(locale.identifier)
        }
        guard await Self.authorize() else {
            throw TranscriptionError.notAuthorized
        }
        let audio = try await Self.exportAudio(from: asset)
        defer { try? FileManager.default.removeItem(at: audio) }
        let words = await Self.recognize(audio: audio, with: recognizer)
        return SpeechGrouping.phrases(from: words)
    }

    private static func authorize() async -> Bool {
        await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status == .authorized)
            }
        }
    }

    private static func exportAudio(from asset: AVURLAsset) async throws -> URL {
        let output = FileManager.default.temporaryDirectory.appendingPathComponent("rtg-audio-\(UUID().uuidString).m4a")
        guard let session = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetAppleM4A) else {
            throw TranscriptionError.audioExportFailed
        }
        session.outputURL = output
        session.outputFileType = .m4a
        await session.export()
        guard session.status == .completed else { throw TranscriptionError.audioExportFailed }
        return output
    }

    /// Timed words. An error from the recognizer (it reports "no speech" as one) ends the task with the words so far.
    private static func recognize(audio: URL, with recognizer: SFSpeechRecognizer) async -> [SpokenSegment] {
        let request = SFSpeechURLRecognitionRequest(url: audio)
        request.requiresOnDeviceRecognition = true
        request.shouldReportPartialResults = false
        request.addsPunctuation = true

        return await withCheckedContinuation { continuation in
            var words: [SpokenSegment] = []
            var finished = false
            recognizer.recognitionTask(with: request) { result, error in
                guard !finished else { return }
                if let result {
                    words += result.bestTranscription.segments.map {
                        SpokenSegment(start: $0.timestamp, end: $0.timestamp + $0.duration, text: $0.substring)
                    }
                    guard result.isFinal else { return }
                } else if error == nil {
                    return
                }
                finished = true
                continuation.resume(returning: words)
            }
        }
    }
}
```

- [ ] **Step 2: Build**

Run: `swift build`
Expected: "Build complete!" (a deprecation warning for `export()` is acceptable).

- [ ] **Step 3: Commit**

```bash
git add Sources/GuideKit/Transcriber.swift
git commit -m "Add on-device transcription"
```

---

### Task 9: GuidePipeline

**Files:**
- Create: `Sources/GuideKit/GuidePipeline.swift`
- Test: `Tests/GuideKitTests/GuidePipelineTests.swift`

- [ ] **Step 1: Write the failing test**

<!-- file: Tests/GuideKitTests/GuidePipelineTests.swift -->
```swift
import Foundation
import Testing
@testable import GuideKit

private struct StubTranscriber: Transcriber {
    let segments: [SpokenSegment]
    func transcribe(url: URL) async throws -> [SpokenSegment] { segments }
}

private struct FailingTranscriber: Transcriber {
    func transcribe(url: URL) async throws -> [SpokenSegment] { throw TranscriptionError.notAuthorized }
}

@Suite struct GuidePipelineTests {
    private let screens = [
        TestVideo.Screen(text: "Open Settings", grey: 0.95),
        TestVideo.Screen(text: "Choose Export", grey: 0.6),
        TestVideo.Screen(text: "Press Save", grey: 0.2),
    ]

    @Test func aSilentRecordingBecomesStepsWithScreenText() async throws {
        let url = try await TestVideo.make(screens: screens)
        defer { try? FileManager.default.removeItem(at: url) }

        let result = try await GuidePipeline().run(url: url, title: "My guide")

        #expect(result.guide.title == "My guide")
        #expect(result.guide.steps.map(\.text) == [
            "On screen: Open Settings",
            "New on screen: Choose Export",
            "New on screen: Press Save",
        ])
        #expect(result.guide.steps.allSatisfy { $0.source == .screenText })
        #expect(result.images.keys.sorted() == ["step-01.png", "step-02.png", "step-03.png"])
        #expect(result.guide.notes.isEmpty)
    }

    @Test func theTitleDefaultsToTheFileName() async throws {
        let url = try await TestVideo.make(screens: [screens[0]])
        defer { try? FileManager.default.removeItem(at: url) }
        let result = try await GuidePipeline().run(url: url)
        #expect(result.guide.title == url.deletingPathExtension().lastPathComponent)
    }

    @Test func narrationBecomesTheStepText() async throws {
        let url = try await TestVideo.make(screens: screens)
        defer { try? FileManager.default.removeItem(at: url) }
        let transcriber = StubTranscriber(segments: [
            SpokenSegment(start: 0.2, end: 1.0, text: "First, open settings."),
            SpokenSegment(start: 2.4, end: 3.2, text: "Then choose export."),
        ])

        let result = try await GuidePipeline(transcriber: transcriber).run(url: url)

        #expect(result.guide.steps.map(\.text) == [
            "First, open settings.",
            "Then choose export.",
            "New on screen: Press Save",
        ])
        #expect(result.guide.steps.map(\.source) == [.spoken, .spoken, .screenText])
    }

    @Test func aTranscriptionFailureFallsBackToScreenTextWithANote() async throws {
        let url = try await TestVideo.make(screens: screens)
        defer { try? FileManager.default.removeItem(at: url) }

        let result = try await GuidePipeline(transcriber: FailingTranscriber()).run(url: url)

        #expect(result.guide.steps.count == 3)
        #expect(result.guide.steps.allSatisfy { $0.source == .screenText })
        #expect(result.guide.notes.count == 1)
        #expect(result.guide.notes[0].hasPrefix("Narration was skipped:"))
    }

    @Test func silenceIsReportedInANote() async throws {
        let url = try await TestVideo.make(screens: screens)
        defer { try? FileManager.default.removeItem(at: url) }
        let result = try await GuidePipeline(transcriber: StubTranscriber(segments: [])).run(url: url)
        #expect(result.guide.notes == ["No speech was found, so the steps use on-screen text."])
    }
}
```

- [ ] **Step 2: Run the test to verify it fails**

Run: `swift test --filter GuidePipelineTests`
Expected: build failure, "cannot find 'GuidePipeline' in scope".

- [ ] **Step 3: Write the pipeline**

<!-- file: Sources/GuideKit/GuidePipeline.swift -->
```swift
import CoreGraphics
import Foundation

/// A finished guide and its screenshots (PNG data by image name).
public struct GuideResult: Sendable {
    public var guide: Guide
    public var images: [String: Data]
}

/// Runs the whole conversion: recording in, guide out.
public struct GuidePipeline {
    /// Seconds between the thumbnails used to detect scenes.
    public var interval = 0.5
    public var detector = SceneDetector()
    /// Screenshots wider than this are scaled down.
    public var maxImageWidth = 1600
    /// Leave `nil` to ignore the audio.
    public var transcriber: (any Transcriber)?

    public init(transcriber: (any Transcriber)? = nil) {
        self.transcriber = transcriber
    }

    /// - Parameters:
    ///   - title: The guide's title. Defaults to the recording's file name.
    ///   - progress: Called with a short status line as each stage starts.
    public func run(url: URL, title: String? = nil, progress: (String) -> Void = { _ in }) async throws -> GuideResult {
        let sampler = FrameSampler(url: url)

        progress("Reading the recording")
        let frames = try await sampler.signatures(interval: interval)
        let scenes = detector.scenes(from: frames)
        guard !scenes.isEmpty else { throw GuideError.notAVideo(url.lastPathComponent) }

        progress("Found \(scenes.count) step\(scenes.count == 1 ? "" : "s"), reading the screen")
        var images: [String: Data] = [:]
        var screenText: [[String]] = []
        for (index, scene) in scenes.enumerated() {
            let image = try await sampler.image(at: scene.screenshotTime)
            screenText.append((try? ScreenTextReader.lines(in: image)) ?? [])
            let scaled = ImageCoding.scaled(image, maxWidth: maxImageWidth)
            images[GuideStep.imageName(for: index + 1)] = try ImageCoding.png(scaled)
        }

        var spoken: [SpokenSegment] = []
        var notes: [String] = []
        if let transcriber {
            progress("Listening for narration")
            do {
                spoken = try await transcriber.transcribe(url: url)
                if spoken.isEmpty {
                    notes.append("No speech was found, so the steps use on-screen text.")
                }
            } catch {
                notes.append("Narration was skipped: \(error.localizedDescription)")
            }
        }

        let steps = StepBuilder.build(scenes: scenes, spoken: spoken, screenText: screenText)
        let guide = Guide(
            title: title ?? url.deletingPathExtension().lastPathComponent,
            steps: steps,
            notes: notes
        )
        return GuideResult(guide: guide, images: images)
    }
}
```

- [ ] **Step 4: Run the test to verify it passes**

Run: `swift test --filter GuidePipelineTests`
Expected: 5 tests pass.

- [ ] **Step 5: Run the whole suite**

Run: `swift test`
Expected: all tests pass.

- [ ] **Step 6: Commit**

```bash
git add Sources/GuideKit/GuidePipeline.swift Tests/GuideKitTests/GuidePipelineTests.swift
git commit -m "Add the conversion pipeline"
```

---

### Task 10: The `rtg` command

**Files:**
- Modify: `Package.swift`
- Create: `Sources/rtg/Info.plist`
- Create: `Sources/rtg/main.swift`
- Modify: `README.md`

- [ ] **Step 1: Add the executable target**

macOS only shows the speech-recognition permission prompt to a program that carries a usage description. A command-line tool has no app bundle, so the `Info.plist` is embedded into the binary with a linker flag.

<!-- file: Package.swift -->
```swift
// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "RecordingToGuide",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "GuideKit", targets: ["GuideKit"]),
        .executable(name: "rtg", targets: ["rtg"]),
    ],
    targets: [
        .target(name: "GuideKit"),
        .executableTarget(
            name: "rtg",
            dependencies: ["GuideKit"],
            exclude: ["Info.plist"],
            linkerSettings: [
                .unsafeFlags([
                    "-Xlinker", "-sectcreate",
                    "-Xlinker", "__TEXT",
                    "-Xlinker", "__info_plist",
                    "-Xlinker", "Sources/rtg/Info.plist",
                ]),
            ]
        ),
        .testTarget(name: "GuideKitTests", dependencies: ["GuideKit"]),
    ]
)
```

<!-- file: Sources/rtg/Info.plist -->
```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleIdentifier</key>
    <string>io.github.raaz786.rtg</string>
    <key>CFBundleName</key>
    <string>rtg</string>
    <key>NSSpeechRecognitionUsageDescription</key>
    <string>rtg transcribes the narration in your screen recording, on this Mac, to write the steps of the guide.</string>
</dict>
</plist>
```

- [ ] **Step 2: Write the command**

<!-- file: Sources/rtg/main.swift -->
```swift
import Foundation
import GuideKit

let usage = """
rtg: turn a screen recording into a step-by-step guide.

Usage: rtg <recording> [options]

Options:
  --out <folder>      Where to write the guide.
                      Default: "<recording name> guide", next to the recording.
  --format <md|html>  md: Markdown with an images folder (default). html: one file.
  --title <text>      Guide title. Default: the recording's file name.
  --locale <id>       Language of the narration, such as en-US or en-IN. Default: en-US.
  --no-speech         Ignore the audio and use on-screen text only.
  --help              Show this message.
"""

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(1)
}

var arguments = Array(CommandLine.arguments.dropFirst())

func value(for option: String) -> String {
    guard !arguments.isEmpty else { fail("Missing value for \(option).") }
    return arguments.removeFirst()
}

var input: String?
var out: String?
var format = GuideFormat.markdown
var title: String?
var locale = "en-US"
var useSpeech = true

while !arguments.isEmpty {
    let argument = arguments.removeFirst()
    switch argument {
    case "--help", "-h":
        print(usage)
        exit(0)
    case "--out":
        out = value(for: argument)
    case "--format":
        guard let parsed = GuideFormat(rawValue: value(for: argument)) else { fail("--format must be md or html.") }
        format = parsed
    case "--title":
        title = value(for: argument)
    case "--locale":
        locale = value(for: argument)
    case "--no-speech":
        useSpeech = false
    default:
        if argument.hasPrefix("--") { fail("Unknown option \(argument).\n\n\(usage)") }
        input = argument
    }
}

guard let input else { fail(usage) }
let recording = URL(fileURLWithPath: input)
guard FileManager.default.fileExists(atPath: recording.path) else { fail("No file at \(recording.path).") }

let folder = out.map { URL(fileURLWithPath: $0) }
    ?? recording.deletingLastPathComponent()
        .appendingPathComponent(recording.deletingPathExtension().lastPathComponent + " guide")

let transcriber: (any Transcriber)? = useSpeech ? AppleSpeechTranscriber(locale: Locale(identifier: locale)) : nil
let pipeline = GuidePipeline(transcriber: transcriber)

do {
    let result = try await pipeline.run(url: recording, title: title) { print($0 + "...") }
    let file = try GuideExporter.write(guide: result.guide, images: result.images, to: folder, format: format)
    for note in result.guide.notes {
        print("Note: \(note)")
    }
    print("Wrote \(result.guide.steps.count) step\(result.guide.steps.count == 1 ? "" : "s") to \(file.path)")
} catch {
    fail("Could not make the guide: \(error.localizedDescription)")
}
```

- [ ] **Step 3: Build and check the command by hand**

Run: `swift build && .build/debug/rtg --help`
Expected: the usage text.

Run: `.build/debug/rtg`
Expected: the usage text on standard error, exit code 1.

Run: `.build/debug/rtg /nope.mov`
Expected: "No file at /nope.mov.", exit code 1.

Run: `.build/debug/rtg README.md --no-speech`
Expected: "Could not make the guide: README.md is not a video this Mac can read.", exit code 1.

Run: `otool -s __TEXT __info_plist .build/debug/rtg | head -3`
Expected: a hex dump (the embedded Info.plist), not an empty section.

- [ ] **Step 4: Document the command in the README**

<!-- file: README.md -->
````markdown
# recording-to-guide

Turn a screen recording into a step-by-step written guide, with screenshots.

Record yourself doing a task once. Get a how-to document you can hand to a teammate or a client.

Everything runs on your Mac. Nothing is uploaded.

## Status

Early. The engine and the `rtg` Terminal command work. The Mac app is next.

## How it works

1. It watches for moments where the screen changes and then settles. Each settled screen becomes a step with one screenshot.
2. If you talked while recording, your words become the step text (transcribed on-device).
3. If the recording is silent, it uses the text that newly appeared on screen.

## Requirements

- macOS 14 or later
- Apple's Command Line Tools (`xcode-select --install`). Full Xcode is not needed.

## Build

```bash
git clone https://github.com/Raaz786/recording-to-guide.git
cd recording-to-guide
swift build -c release
```

## Use

```bash
.build/release/rtg "My recording.mov"
```

This writes a folder named `My recording guide` next to the recording, holding `guide.md` and an `images` folder.

Options:

| Option | What it does |
|---|---|
| `--out <folder>` | Where to write the guide |
| `--format html` | One self-contained HTML file instead of Markdown |
| `--title <text>` | Guide title (default: the recording's file name) |
| `--locale <id>` | Language of the narration, such as `en-US` or `en-IN` |
| `--no-speech` | Ignore the audio and use on-screen text only |

The first time it transcribes narration, macOS asks for permission to use speech recognition.

## Limits

- Narration works for languages Apple's on-device speech recognition supports. Others fall back to on-screen text.
- A video does not record clicks, so steps come from screen changes.
- Silent recordings give rougher step text than narrated ones.

## Development

```bash
swift test
```

Design notes are in `docs/superpowers/specs`.

## License

MIT
````

- [ ] **Step 5: Run the whole suite**

Run: `swift test`
Expected: all tests pass.

- [ ] **Step 6: Commit**

```bash
git add Package.swift Sources/rtg README.md
git commit -m "Add the rtg command"
```

---

### Task 11: Check against real recordings and tune

**Files:**
- Modify (only if tuning is needed): `Sources/GuideKit/SceneDetector.swift`, `Tests/GuideKitTests/SceneDetectorTests.swift`, `docs/superpowers/specs/2026-12-26-recording-to-guide-design.md`

Sample recordings are in `private/samples/` (ignored by Git): `short-10s.mov`, `medium-50s.mov`, `long-162s.mov`.

- [ ] **Step 1: Build a release binary**

Run: `swift build -c release`
Expected: "Build complete!"

- [ ] **Step 2: Run the silent path on each sample and time it**

```bash
for name in short-10s medium-50s long-162s; do
  /usr/bin/time -p .build/release/rtg "private/samples/$name.mov" --no-speech --out "private/out/$name"
done
```

Expected: each run prints the number of steps and the path to `guide.md`. Processing should take well under the length of the recording.

- [ ] **Step 3: Read each guide and its screenshots**

For each guide, check:
- Every meaningful screen change in the recording has a step.
- No two neighbouring steps show the same screen.
- Screenshots are sharp and not caught mid-animation.

If steps are missing, lower `changeThreshold` or `sceneThreshold`. If there are near-duplicate steps, raise `sceneThreshold`. If screenshots are mid-animation, raise `minSceneDuration`. Change one default at a time, rerun Step 2, and keep `swift test` green (update the synthetic tests only if a default they rely on changed).

- [ ] **Step 4: Run with narration on one sample**

Run: `.build/release/rtg private/samples/medium-50s.mov --locale en-IN --out private/out/medium-50s-speech`

Expected: either spoken text in the steps, or a "Note:" line that says why narration was skipped. Both are correct behaviour; record which one happened.

- [ ] **Step 5: Check HTML export**

Run: `.build/release/rtg private/samples/short-10s.mov --no-speech --format html --out private/out/short-html`
Expected: one `guide.html` that opens in a browser and shows the screenshots.

- [ ] **Step 6: Record the final defaults in the spec and commit**

Update the "Scene detection" section of the spec so the thresholds and the difference measure match the code.

```bash
git add -A Sources Tests docs
git commit -m "Tune scene detection against real recordings"
```

---

## Changes made during execution

Tasks 1 to 10 were carried out as written, apart from one API name in `TestVideo.swift` (`finishWriting()`), which is corrected above. Task 11 led to these changes, which the task text above does not show:

- **Speech helper.** Asking for speech permission from a Terminal command made macOS stop the process. `Sources/rtg/SpeechHelper.swift` now runs recognition in a helper copy of `rtg` that is its own responsible process. See "Speech permission in the `rtg` command" in the spec.
- **`AudioExtractor`.** Audio export moved out of `AppleSpeechTranscriber` into its own public unit, and `AppleSpeechTranscriber.transcribeAudio(at:)` became public, so the helper can be handed an audio file. `SpokenSegment` is `Codable`. Tests: `Tests/GuideKitTests/AudioExtractorTests.swift`.
- **Progress output** is line-buffered, so it shows when piped.
- **Thresholds were not changed.** On a 50-second click-through recording the defaults found 9 steps, all distinct and sharp. Raising `minSceneDuration` to 1.5 s dropped 6 of them, because real screens were often held for only about a second.

The code in the repository is the source of truth where it differs from the blocks above.
