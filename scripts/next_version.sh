#!/bin/bash
# Prints the version that the commits since the last release call for, or nothing when none of them needs one.
# "feat" raises the middle number, "fix", "perf" and "revert" the last one, and "!" as in "feat!:" the first one.
set -euo pipefail

last=$(git describe --tags --abbrev=0 --match 'v[0-9]*')
IFS=. read -r major minor patch <<< "${last#v}"
subjects=$(git log --format=%s "$last..HEAD")

if grep -qE '^[a-z]+(\([^)]*\))?!: ' <<< "$subjects"; then
    echo "$((major + 1)).0.0"
elif grep -qE '^feat(\([^)]*\))?: ' <<< "$subjects"; then
    echo "$major.$((minor + 1)).0"
elif grep -qE '^(fix|perf|revert)(\([^)]*\))?: ' <<< "$subjects"; then
    echo "$major.$minor.$((patch + 1))"
fi
