#!/bin/bash
# Builds "Recording to Guide.app" into dist/, for Apple silicon and Intel Macs,
# plus a zip of it for sharing.
set -euo pipefail
cd "$(dirname "$0")/.."

APP="dist/Recording to Guide.app"
ZIP="dist/Recording-to-Guide.zip"

BINARIES=()
for arch in arm64 x86_64; do
    swift build -c release --arch "$arch" --product RecordingToGuide
    BINARIES+=("$(swift build -c release --arch "$arch" --show-bin-path)/RecordingToGuide")
done

rm -rf "$APP" "$ZIP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
lipo -create "${BINARIES[@]}" -output "$APP/Contents/MacOS/RecordingToGuide"
cp Sources/RecordingToGuide/Info.plist "$APP/Contents/Info.plist"
cp Sources/RecordingToGuide/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"

# Ad-hoc signature: enough to run. Opening it without a macOS warning on other Macs needs a Developer ID.
codesign --force --sign - "$APP"

ditto -c -k --keepParent "$APP" "$ZIP"

echo "Built $APP"
echo "Zipped $ZIP"
