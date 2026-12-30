#!/bin/sh
# Builds the screen saver into .build/Pond.saver. The Swift package manager cannot make such a bundle, so this calls the
# compiler for the files that the app and the screen saver share. macOS runs screen savers as arm64e.
# It is linked as a bundle, because Homebrew changes the name inside a library and so breaks the signature around it.
set -eu
cd "$(dirname "$0")/.."

out=.build/saver
bundle=.build/Pond.saver
mkdir -p "$out" "$bundle/Contents/MacOS"

pids=""
for arch in arm64 arm64e; do
  swiftc -O -wmo -swift-version 6 -default-isolation MainActor -target "$arch-apple-macosx15.0" -module-name PondSaver \
    -emit-library -Xlinker -bundle -o "$out/Pond-$arch" Sources/Pond/Shared/*.swift Sources/PondSaver/*.swift &
  pids="$pids $!"
done
for pid in $pids; do wait "$pid"; done

lipo -create "$out/Pond-arm64" "$out/Pond-arm64e" -output "$bundle/Contents/MacOS/Pond"
cp Sources/PondSaver/Info.plist "$bundle/Contents/Info.plist"
