<p align="center"><img src="branding/mark.svg" width="96" height="96" alt="Recording to Guide logo"></p>

# recording-to-guide

Turn a screen recording into a step-by-step written guide, with screenshots.

Record yourself doing a task once. Get a how-to document you can hand to a teammate or a client.

Everything runs on your Mac. Nothing is uploaded.

## Status

Early. The Mac app and the `rtg` Terminal command both work. There is no downloadable release yet; build it from source.

## The app

```bash
git clone https://github.com/Raaz786/recording-to-guide.git
cd recording-to-guide
scripts/build-app.sh
open "dist/Recording to Guide.app"
```

1. Drop a screen recording on the window, or choose one.
2. Fix the step text and delete the steps you do not want.
3. Export a Markdown folder or one HTML file.

If you talk in your recordings, pick your language under Narration first. The first time, macOS asks whether the app may use speech recognition. For a language that is not in the list, choose None.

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
- `branding/` holds the logo and the colour, type and voice rules. Run `scripts/make-icon.sh` after changing the logo.

## Development

```bash
swift test
```

Design notes are in `docs/superpowers/specs`.

## License

MIT
