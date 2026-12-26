# recording-to-guide: design

Date: 2026-12-26
Status: approved

## Goal

A free, open-source Mac app that turns a screen recording into a step-by-step written guide with screenshots. The user drops a `.mov` or `.mp4` onto the app, corrects the detected steps, and exports the guide.

## Decisions

| Question | Decision |
|---|---|
| Narrated or silent recordings | Both. Use the voice when present, fall back to on-screen text when silent. |
| Who writes the step text | Offline by default. An optional AI rewrite uses the user's own API key. |
| Form | Native Mac app. A Terminal command ships alongside it. |
| Language and tooling | Swift, Swift Package Manager, Apple frameworks only. No third-party dependencies. Builds with the Command Line Tools; full Xcode is not required. |
| Minimum macOS | 14 |
| License | MIT |

## Architecture

One Swift package with three targets:

- `GuideKit`: library. The whole pipeline, no user interface.
- `rtg`: command-line executable. A thin wrapper around `GuideKit`.
- `RecordingToGuide`: the SwiftUI app (milestone 2). A thin wrapper around `GuideKit`.

### GuideKit units

Each unit has one job and can be tested alone.

| Unit | Job | Depends on |
|---|---|---|
| `FrameSampler` | Reads the video. Returns a small greyscale thumbnail every 0.5 s, and full-size frames at requested times. | AVFoundation |
| `SceneDetector` | Pure function. Takes the thumbnails, returns scenes: stretches where the screen is stable, split wherever it changes and settles. | nothing |
| `ScreenTextReader` | Reads the text in one image. | Vision |
| `Transcriber` (protocol) | Turns the audio track into timed spoken segments. First implementation: `AppleSpeechTranscriber`, on-device. | Speech |
| `AudioExtractor` | Writes the recording's sound to a temporary audio file, which is what the speech API reads. | AVFoundation |
| `SpeechGrouping` | Pure function. Joins timed words into phrases, split at sentence ends and pauses. | nothing |
| `StepBuilder` | Pure function. Combines scenes, spoken segments and on-screen text into ordered steps. | nothing |
| `GuideExporter` | Writes the guide as Markdown plus an images folder, or as one self-contained HTML file. | Foundation |
| `GuidePipeline` | Runs the units in order and reports progress. | all of the above |

### Data flow

```
recording
  -> FrameSampler (thumbnails)
  -> SceneDetector (scenes, one screenshot time each)
  -> FrameSampler (full-size screenshot per scene)
  -> ScreenTextReader (text per screenshot)
  -> Transcriber (spoken segments, if there is usable audio)
  -> StepBuilder (steps)
  -> GuideExporter (guide.md + images/, or guide.html)
```

### Scene detection

1. Each thumbnail is 96 x 60 greyscale. The difference between two thumbnails is the share of pixels (0 to 1) whose brightness changed by more than 16 out of 255. Counting changed pixels, not averaging brightness, keeps a small low-contrast change such as a menu opening visible.
2. A frame is "changed" when its difference from the previous frame exceeds `changeThreshold` (default 0.004).
3. A changed frame starts a new run of frames. A run is a settled screen if it holds still for at least `minSceneDuration` (default 1.0 s); shorter runs are transitions and are skipped. The final run is always considered, so the last screen is kept even if the recording ends quickly.
4. A settled screen becomes a new scene only if it differs from the previous kept scene by more than `sceneThreshold` (default 0.01). Otherwise the previous scene is extended. This drops flicker and cursor-only movement.
5. The screenshot for a scene is its last settled frame.

Thresholds are parameters, so they can be tuned against real recordings.

### Step text

For each scene, in order of preference:

1. **Spoken**: the words spoken during the scene. A spoken segment belongs to the scene that contains its midpoint.
2. **Screen text**: text lines that are on this screenshot but were not on the previous one, largest first, limited to a few lines. Written as "New on screen: ...".
3. **None**: a placeholder the user fills in.

Each step records which source produced its text.

### Export

- Markdown: `guide.md` with a title, a numbered heading per step, the step text and the image. Screenshots go to `images/step-01.png` and so on.
- HTML: one file with the images embedded, for sending to someone.

### Speech permission in the `rtg` command

macOS grants privacy permissions to the "responsible" process, which for a Terminal command is the app that launched it. That app has no speech-recognition usage text, so macOS stops any command that asks for speech permission from under it. `rtg` therefore runs the recognition in a helper: a second copy of itself, started as its own responsible process, carrying an embedded `Info.plist`. The main process extracts the audio, hands the helper a temporary audio file, and reads the phrases back as JSON. If the helper is refused or stopped, the main process continues with on-screen text.

The app does not need this. An app is its own responsible process and uses `AppleSpeechTranscriber` directly.

### The app

- One window with three screens: drop, working, editor.
- `AppModel` holds the state (`empty`, `working`, `ready`, `failed`) and performs the actions. Views only display and edit it.
- The narration language is chosen on the drop screen from the languages this Mac can transcribe on-device, plus "None". The choice is remembered.
- While editing, steps keep the numbers they were created with. `GuideResult.renumbered()` numbers them 1, 2, 3 once, at export, and renames their images to match.
- Export uses the standard save panel and then shows the result in Finder.
- `scripts/build-app.sh` wraps the built binary into `dist/Recording to Guide.app` and signs it ad hoc.
- `--snapshot <png>` saves a picture of the window and quits, so the app's appearance can be checked, and its screenshots made, from a script. Options: `--recording <file>`, `--narration <locale>`, `--width` and `--height`, `--scroll <points>`.

## Error handling

- File is not a readable video: stop with a clear message.
- No audio track, silent audio, speech permission denied, or locale unsupported on-device: skip transcription, continue with screen text, and say so in the result.
- No scene changes detected: produce a one-step guide from the last frame.
- Export folder exists: write into it; never delete existing files outside the guide's own files.

## Testing

- `SceneDetector` and `StepBuilder` are pure and get unit tests with synthetic input.
- `GuideExporter` is tested by writing to a temporary folder.
- `FrameSampler`, `ScreenTextReader` and the pipeline are tested against a short video generated in the test.
- Manual check: run `rtg` on real recordings and read the guide.

## Milestones

1. **Engine and `rtg` command.** The full offline pipeline, tested on real recordings.
2. **The app.** Drop area, step list with editable text and delete, export.
3. **Optional AI rewrite.** A `StepWriter` protocol with a Claude implementation using the user's key, stored in the Keychain.

## Known limits

- Apple's on-device speech recognition has no Malayalam. Narration in an unsupported language falls back to screen text. Whisper can be added later behind the `Transcriber` protocol.
- A video does not record clicks, so steps come from screen changes, not from input events.
- Every pause while scrolling counts as a settled screen. A recording that scrolls through a long page gives many steps (34 from one 162-second spreadsheet walkthrough). The app's delete button handles this; a "fewer steps" control or scroll detection can come later.
- Without a paid Apple Developer account the app is not notarized. People who download it must approve it once in System Settings.

## Out of scope for now

PDF export, cursor and click highlighting, step merging and reordering, recording from inside the app, automatic updates.
