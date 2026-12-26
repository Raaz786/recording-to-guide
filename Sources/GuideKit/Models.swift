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
public struct SpokenSegment: Equatable, Sendable, Codable {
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
