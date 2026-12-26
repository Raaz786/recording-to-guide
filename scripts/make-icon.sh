#!/bin/bash
# Rebuilds the app icon (AppIcon.icns) and the website icons from branding/app-icon.svg.
# Run this after changing the logo. The results are committed, so a normal build does not need it.
set -euo pipefail
cd "$(dirname "$0")/.."

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
swiftc -O scripts/render-svg.swift -o "$WORK/render-svg"

ICONSET="$WORK/AppIcon.iconset"
mkdir -p "$ICONSET"
for size in 16 32 128 256 512; do
    "$WORK/render-svg" branding/app-icon.svg "$ICONSET/icon_${size}x${size}.png" "$size"
    "$WORK/render-svg" branding/app-icon.svg "$ICONSET/icon_${size}x${size}@2x.png" "$((size * 2))"
done
iconutil --convert icns "$ICONSET" --output Sources/RecordingToGuide/AppIcon.icns

mkdir -p website/assets
"$WORK/render-svg" branding/mark.svg website/assets/apple-touch-icon.png 180
"$WORK/render-svg" branding/mark.svg website/assets/icon-512.png 512

echo "Wrote Sources/RecordingToGuide/AppIcon.icns and the website icons"
