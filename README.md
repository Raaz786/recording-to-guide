<p align="center"><img src="branding/mark.svg" width="96" height="96" alt="Recording to Guide logo"></p>

# recording-to-guide

Turn a screen recording into a step-by-step written guide, with screenshots.

Record yourself doing a task once. Get a how-to document you can hand to a teammate or a client.

Everything runs on your Mac. Nothing is uploaded.

![The app showing a guide made from a screen recording](website/assets/screenshot-editor.png)

## Who it is for

Agency owners and freelancers who train people, and anyone who explains the same process more than once.

- **Agency owners:** record a process once and hand a new team member a written guide. Over time the guides become your operating manual.
- **Freelancers:** hand over the work with instructions. Record how the client does the task, export the guide, send one file.
- **When you are the one being trained:** run the recording of a walkthrough through the app and keep the steps as your own notes.

Client screens often show private data. Nothing is uploaded, so recordings and guides stay on your Mac until you share them.

## Status

Early. The Mac app and the `rtg` Terminal command both work.

## The app

1. Download `Recording-to-Guide.zip` from the [releases page](https://github.com/Raaz786/recording-to-guide/releases), unzip it, and move the app to Applications. It runs on Apple silicon and Intel Macs.
2. Open it. Apple has not verified the app yet, so macOS blocks it the first time: go to System Settings > Privacy & Security and choose **Open Anyway**.
3. Drop a screen recording on the window, or choose one.
4. Fix the step text and delete the steps you do not want.
5. Export a Markdown folder or one HTML file.

If you talk in your recordings, pick your language under Narration first. The first time, macOS asks whether the app may use speech recognition. For a language that is not in the list, choose None.

To build the app yourself instead:

```bash
git clone https://github.com/Raaz786/recording-to-guide.git
cd recording-to-guide
scripts/build-app.sh
open "dist/Recording to Guide.app"
```

## How it works

1. It watches for moments where the screen changes and then settles. Each settled screen becomes a step with one screenshot.
2. If you talked while recording, your words become the step text (transcribed on-device).
3. If the recording is silent, it uses the text that newly appeared on screen.

## Requirements

- macOS 14 or later
- Apple's Command Line Tools (`xcode-select --install`). Full Xcode is not needed.

## The Terminal command: build

```bash
git clone https://github.com/Raaz786/recording-to-guide.git
cd recording-to-guide
swift build -c release
```

## The Terminal command: use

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

The first time it transcribes narration, macOS asks whether `rtg` may use speech recognition. If you decline, the guide is still made, from on-screen text. You can change the answer in System Settings > Privacy & Security > Speech Recognition.

## Limits

- Narration works for languages Apple's on-device speech recognition supports. Others fall back to on-screen text.
- A video does not record clicks, so steps come from screen changes.
- Silent recordings give rougher step text than narrated ones.
- Every pause while scrolling becomes a step, so a recording that scrolls through a long page gives many steps.

## Website and brand

- `website/` is the project's website: plain static files with no build step. `netlify.toml` tells Netlify to serve that folder.
- `demo/` is a Remotion project that makes the demo recording, the gallery images and the demo video. See `demo/README.md`.
- `branding/` holds the logo and the colour, type and voice rules. Run `scripts/make-icon.sh` after changing the logo.

## Development

```bash
swift test
```

Design notes are in `docs/superpowers/specs`.

## License

MIT
