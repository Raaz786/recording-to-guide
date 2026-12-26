#!/bin/bash
# Runs the real app and the rtg command on the demo recording, and saves what they produce
# into public/captures for the gallery images and the demo video.
#
# Needs: out/demo-recording.mp4 (render DemoRecording first) and a built app (../scripts/build-app.sh).
# The first run asks for speech-recognition permission, once for the app and once for rtg.
set -euo pipefail
cd "$(dirname "$0")/.."

APP="../dist/Recording to Guide.app"
RTG="../.build/arm64-apple-macosx/release/rtg"
OUT="$PWD/public/captures"
TITLE="Send a client their monthly report"

# The app is started with "open", so it runs as itself and can ask for its own permissions.
# It is given files in a temporary folder, which needs no folder permission.
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
cp out/demo-recording.mp4 "$WORK/$TITLE.mp4"
mkdir -p "$OUT"
cp out/demo-recording.mp4 "$OUT/demo-recording.mp4"

capture() {
  local name="$1"; shift
  rm -f "$WORK/$name.png"
  open -n "$APP" --args --snapshot "$WORK/$name.png" --width 1270 --height 760 "$@"
  for _ in $(seq 1 90); do [ -f "$WORK/$name.png" ] && break; sleep 1; done
  sleep 1
  cp "$WORK/$name.png" "$OUT/$name.png"
  echo "Captured $name"
}

capture app-drop
capture app-editor-1 --recording "$WORK/$TITLE.mp4" --narration en-US
capture app-editor-3 --recording "$WORK/$TITLE.mp4" --narration en-US --scroll 1130
capture app-editor-5 --recording "$WORK/$TITLE.mp4" --narration en-US --scroll 2260

(cd .. && swift build -c release --arch arm64 --product rtg)
"$RTG" out/demo-recording.mp4 --locale en-US --title "$TITLE" --format html --out "$WORK/guide"
cp "$WORK/guide/guide.html" "$OUT/guide.html"
echo "Wrote $OUT"
