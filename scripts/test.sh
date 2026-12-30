#!/bin/sh
# Builds Pond, draws a day and a night picture with the app and runs the screen saver for a moment, without a window.
# The app itself is not started, because it would replace the system wallpaper of this Mac.
set -eu
cd "$(dirname "$0")/.."

scripts/build.sh
out=.build/test
mkdir -p "$out"
swiftc -swift-version 6 -default-isolation MainActor -target arm64-apple-macosx15.0 -o "$out/smoke" Tests/smoke.swift &
compile=$!
.build/Pond.app/Contents/MacOS/Pond --snapshot "$out/day.png" laptop
.build/Pond.app/Contents/MacOS/Pond --snapshot "$out/night.png" laptop night
wait "$compile"
"$out/smoke" "$out/day.png" "$out/night.png" .build/Pond.saver
