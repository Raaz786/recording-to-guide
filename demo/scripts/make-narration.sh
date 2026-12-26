#!/bin/bash
# Speaks the narration for the demo recording with the Mac's built-in voice.
set -euo pipefail
cd "$(dirname "$0")/.."

mkdir -p public/narration
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

lines=(
  "Open the client you want to report on."
  "Open the Reports tab."
  "Click New report."
  "Choose the month, then press Create."
  "Check the numbers, then press Send to client."
  "The client gets the report by email."
)

for index in "${!lines[@]}"; do
  number=$((index + 1))
  say -v Samantha -o "$WORK/step-$number.aiff" "${lines[$index]}"
  ffmpeg -loglevel error -y -i "$WORK/step-$number.aiff" -ar 44100 -ac 2 "public/narration/step-$number.wav"
done
echo "Wrote public/narration"
