#!/bin/sh
# Prints the version a commit builds (CFBundleShortVersionString), HEAD by
# default: the major and minor of Bundle/Info.plist at that commit, and as
# the patch the number of commits since the one that set that major and
# minor. The commit that changes 0.2.0 to 0.3.0 builds 0.3.0, the next one
# 0.3.1. The patch written in the plist is ignored.
# Reads the plist with sed, not plutil, so release.yml runs it on Linux.
# Usage: scripts/version.sh [<commit>]
set -eu

cd "$(dirname "$0")/.."

revision=$(git rev-parse --verify "${1:-HEAD}^{commit}")

major_minor() {
    git show "$1:Bundle/Info.plist" |
        sed -n '/<key>CFBundleShortVersionString<\/key>/{n;s/.*<string>\([0-9]*\.[0-9]*\)\.[0-9]*<\/string>.*/\1/p;}'
}

current=$(major_minor "$revision")
if [ -z "$current" ]; then
    echo "version.sh: Bundle/Info.plist at $revision has no X.Y.Z CFBundleShortVersionString" >&2
    exit 1
fi

# The commits that changed the plist, newest first: the oldest of the run
# that still holds this major and minor is the one that set it.
anchor=
for commit in $(git log --format=%H "$revision" -- Bundle/Info.plist); do
    [ "$(major_minor "$commit")" = "$current" ] || break
    anchor=$commit
done

echo "$current.$(git rev-list --count "${anchor:?}..$revision")"
