#!/bin/sh
# Turns on the Git hooks and looks for the tools. Safe to run again.
set -eu
cd "$(dirname "$0")/.."

git config core.hooksPath .githooks

wanted=$(cat .swift-version)
found=$(swiftc --version 2>/dev/null | sed -nE 's/.*Swift version ([0-9]+\.[0-9]+).*/\1/p' | head -n 1)
if [ -z "$found" ]; then
  echo "Swift is missing. Install it with: xcode-select --install" >&2
  exit 1
fi
if [ "$found" != "$wanted" ]; then
  echo "Note: this is Swift $found, the checks use $wanted. Its formatter may ask for other line breaks." >&2
fi
if ! command -v gitleaks >/dev/null; then
  echo "Note: commits need Gitleaks. Install it with: brew install gitleaks" >&2
fi
echo "Ready. Build and start Pond with scripts/install.sh"
