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
