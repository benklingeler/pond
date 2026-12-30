#!/bin/sh
# Everything that has to pass before a commit: format, documents, scripts, build and tests.
set -eu
cd "$(dirname "$0")/.."

swift format lint --strict --recursive Sources Tests demo Package.swift &
format=$!
scripts/check-docs.sh &
documents=$!
# CI runs ShellCheck in any case, so it is optional here.
if command -v shellcheck >/dev/null; then shellcheck scripts/*.sh .githooks/*; fi
wait "$format" || { echo "Format: run scripts/format.sh, then fix what is left by hand." >&2; exit 1; }
wait "$documents"

scripts/test.sh
# The drawing tool is not part of the app, so a change in Sources can break it unseen.
swiftc -typecheck -swift-version 6 -default-isolation MainActor -target arm64-apple-macosx15.0 -module-name Demo Sources/Pond/Shared/*.swift demo/*.swift
echo "all checks ok"
