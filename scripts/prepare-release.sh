#!/bin/bash
# Prepares a release on a branch of its own: next version, CHANGELOG.md and both Info.plist files. Publishes nothing.
# Needs uv (https://docs.astral.sh/uv), which runs the pinned git-cliff without installing it.
set -euo pipefail
cd "$(dirname "$0")/.."

cliff() {
  uvx --quiet --from git-cliff==2.14.2 git-cliff --offline "$@" 2>/dev/null
}

command -v uvx >/dev/null || { echo "uv is missing. Install it, for example with: brew install uv" >&2; exit 1; }
cliff --version >/dev/null || { echo "git-cliff does not start. Look with: uvx --from git-cliff==2.14.2 git-cliff --version" >&2; exit 1; }
[ -z "$(git status --porcelain)" ] || { echo "Commit or stash your changes first." >&2; exit 1; }
git fetch --quiet --tags 2>/dev/null || echo "Could not fetch tags, using the local ones." >&2

if ! cliff --unreleased --strip all | grep -q '^- '; then
  echo "Nothing to release: no feat, fix, perf, revert or breaking change since the last tag."
  exit 0
fi

tag=$(cliff --bumped-version)
version=${tag#v}
[[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Not a version with three numbers: $tag" >&2; exit 1; }

git switch --quiet --create "release/v$version"
touch CHANGELOG.md
cliff --unreleased --tag "v$version" --prepend CHANGELOG.md
build=$(($(plutil -extract CFBundleVersion raw Info.plist) + 1))
for plist in Info.plist Sources/PondSaver/Info.plist; do
  plutil -replace CFBundleShortVersionString -string "$version" "$plist"
  plutil -replace CFBundleVersion -string "$build" "$plist"
done
git add CHANGELOG.md Info.plist Sources/PondSaver/Info.plist
git commit --quiet -m "chore(release): v$version"

echo "Version $version is ready on the branch release/v$version. Read CHANGELOG.md, then:"
echo "  git push -u origin release/v$version"
echo "and open a pull request. The merge creates the tag and the release. Homebrew comes after that, see RUNBOOK.md."
