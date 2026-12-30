#!/bin/sh
# Builds Pond and its screen saver, installs both for this user and starts the app.
set -eu
cd "$(dirname "$0")/.."

swift build -c release
scripts/build-saver.sh
app="$HOME/Applications/Pond.app"
savers="$HOME/Library/Screen Savers"

pkill -x Pond || true
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$savers"
cp .build/release/Pond "$app/Contents/MacOS/Pond"
cp Info.plist "$app/Contents/Info.plist"
cp LICENSE-ICONS.md "$app/Contents/Resources/"

# A real certificate keeps the calendar permission across builds, "-" signs without one.
identity=$(security find-identity -v -p codesigning | awk '/1\)/ { print $2; exit }')
codesign --force --sign "${identity:--}" "$app"
codesign --force --sign "${identity:--}" .build/Pond.saver
ditto .build/Pond.saver "$savers/Pond.saver"
open "$app"
