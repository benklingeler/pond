#!/bin/sh
# Builds .build/Pond.app and .build/Pond.saver. Homebrew runs this too, on a source archive without Git and without
# network. Whatever is passed goes to "swift build".
set -eu
cd "$(dirname "$0")/.."

scripts/build-saver.sh &
saver=$!
swift build -c release "$@"
wait "$saver"

app=.build/Pond.app
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp .build/release/Pond "$app/Contents/MacOS/Pond"
cp Info.plist "$app/Contents/Info.plist"
cp brand/AppIcon.icns LICENSE LICENSE-ICONS.md "$app/Contents/Resources/"
codesign --force --sign - "$app"
codesign --force --sign - .build/Pond.saver
echo "built $app and .build/Pond.saver"
