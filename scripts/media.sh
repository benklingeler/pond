#!/bin/sh
# Draws the icon and the pictures of the README from the code of the app. Opens no window. Needs ffmpeg.
set -eu
cd "$(dirname "$0")/.."

out=.build/demo
mkdir -p "$out" brand docs/media

# The settings window is in the app, so the app draws it.
scripts/build.sh
for theme in light dark; do
  .build/Pond.app/Contents/MacOS/Pond --snapshot "docs/media/settings-$theme.png" settings more "$theme"
done

swiftc -O -wmo -swift-version 6 -default-isolation MainActor -target arm64-apple-macosx15.0 -module-name Demo \
  -o "$out/demo" Sources/Pond/Shared/*.swift demo/*.swift

"$out/demo" brand brand "$out/AppIcon.iconset" &
brand=$!
"$out/demo" stills docs/media &
stills=$!
"$out/demo" day docs/media/day.mp4 &
day=$!
wait "$brand"
wait "$stills"
wait "$day"

iconutil -c icns "$out/AppIcon.iconset" -o brand/AppIcon.icns
# GitHub plays no video from a repository inside a README, so the README shows a GIF. Two pixels for one of the pond.
ffmpeg -y -loglevel error -i docs/media/day.mp4 \
  -vf "fps=10,scale=980:636:flags=neighbor,split[a][b];[a]palettegen=max_colors=128[p];[b][p]paletteuse=dither=none" docs/media/day.gif
ls -lh brand docs/media
