#!/bin/bash
# Fails if a document names a file or folder of this repo that is gone.
set -euo pipefail
cd "$(dirname "$0")/.."

dead=0
report() {
  echo "$1: $2 does not exist" >&2
  dead=1
}

for doc in *.md; do
  [ "$doc" != CHANGELOG.md ] || continue

  # Links and pictures
  while read -r path; do
    [ -e "$path" ] || report "$doc" "$path"
  done < <({ grep -oE '\]\([^)# ]+' "$doc" | cut -c3-; grep -oE '(src|srcset|href)="[^"# ]+' "$doc" | cut -d'"' -f2; } | grep -vE '^[a-z]+:')

  # Paths in code spans and commands, if they start in a folder of this repo. What Git ignores comes from a build.
  while read -r path; do
    [ ! -d "${path%%/*}" ] || [ -e "$path" ] || git check-ignore -q "$path" || report "$doc" "$path"
  done < <(grep -oE '(^|`)(\./)?[A-Za-z0-9_.-]+(/[A-Za-z0-9_.-]+)+' "$doc" | tr -d '`')
done

[ "$dead" -eq 0 ] || exit 1
echo "documents ok"
