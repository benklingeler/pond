#!/bin/sh
# Builds Pond and its screen saver, installs both for this user and starts the app.
set -eu
cd "$(dirname "$0")/.."

scripts/build.sh
app="$HOME/Applications/Pond.app"
savers="$HOME/Library/Screen Savers"

# A real certificate keeps the calendar permission across builds, "-" signs without one.
identity=$(security find-identity -v -p codesigning | awk '/1\)/ { print $2; exit }')
codesign --force --sign "${identity:--}" .build/Pond.app
codesign --force --sign "${identity:--}" .build/Pond.saver

pkill -x Pond || true
mkdir -p "$HOME/Applications" "$savers"
ditto .build/Pond.app "$app"
ditto .build/Pond.saver "$savers/Pond.saver"
open "$app"
