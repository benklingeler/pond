#!/bin/sh
# Builds Pond, installs it to ~/Applications and starts it.
set -eu
cd "$(dirname "$0")/.."

swift build -c release
bundle="$HOME/Applications/Pond.app"

pkill -x Pond || true
mkdir -p "$bundle/Contents/MacOS" "$bundle/Contents/Resources"
cp .build/release/Pond "$bundle/Contents/MacOS/Pond"
cp Info.plist "$bundle/Contents/Info.plist"
cp LICENSE-ICONS.md "$bundle/Contents/Resources/"

# A real certificate keeps the calendar permission across builds, "-" signs without one.
identity=$(security find-identity -v -p codesigning | awk '/1\)/ { print $2; exit }')
codesign --force --sign "${identity:--}" "$bundle"
open "$bundle"
