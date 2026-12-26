# Demo assets

A [Remotion](https://www.remotion.dev) project that makes everything used to show the app off:

| Composition | What it is |
|---|---|
| `DemoRecording` | A made-up screen recording: someone sends a client their monthly report in a fictional tool called Harbor. Nothing in it is real data. |
| `gallery-1-editor` to `gallery-4-export` | Gallery images, 1270 x 760. |
| `DemoVideo` | The 34-second demo video, 1920 x 1080, silent with captions. |

The app screens and the exported guide in the gallery and the video are real: they are captured by running the app on `DemoRecording`.

## Make everything

```bash
npm install
scripts/make-narration.sh
npx remotion render DemoRecording out/demo-recording.mp4
../scripts/build-app.sh
scripts/make-captures.sh
for id in gallery-1-editor gallery-2-drop gallery-3-steps gallery-4-export; do npx remotion still $id out/$id.png --scale=2; done
npx remotion render DemoVideo out/demo-video.mp4
```

`scripts/make-captures.sh` opens the app four times and closes it again. The first time, macOS asks whether the app and the `rtg` command may use speech recognition.

`public/narration`, `public/captures` and `out` are generated, so Git ignores them.

## Preview

```bash
npx remotion studio
```

## Licence note

Remotion is free for individuals and for companies of up to three people. Larger companies need a Remotion licence: see https://www.remotion.dev/docs/license.
