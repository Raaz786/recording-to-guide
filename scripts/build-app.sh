#!/bin/bash
# Builds "Recording to Guide.app" into dist/.
set -euo pipefail
cd "$(dirname "$0")/.."

swift build -c release --product RecordingToGuide
BINARY="$(swift build -c release --show-bin-path)/RecordingToGuide"
APP="dist/Recording to Guide.app"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BINARY" "$APP/Contents/MacOS/RecordingToGuide"
cp Sources/RecordingToGuide/Info.plist "$APP/Contents/Info.plist"
cp Sources/RecordingToGuide/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"

# Ad-hoc signature: enough to run on this Mac. Sharing the app without a warning needs a Developer ID.
codesign --force --sign - "$APP"

echo "Built $APP"
