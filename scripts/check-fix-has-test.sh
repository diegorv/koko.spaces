#!/usr/bin/env bash
# A `fix:` commit that changes app code (Sources/) must also change a test
# (Tests/ or e2e/), or say why it cannot with a `Test-Exempt: <reason>`
# trailer. Checks every non-merge commit in a revision range. Used by
# .github/workflows/commit-policy.yml, and by hand to replay history.
#
# Usage: check-fix-has-test.sh <rev-range>   e.g. origin/main..HEAD, <sha>^!
# Exit:  1 when any commit breaks the rule; each one is listed by sha.
#
# bash 3.2 compatible (macOS /bin/bash).

set -euo pipefail

RANGE="${1:?usage: check-fix-has-test.sh <rev-range>}"

CODE_RE='^Sources/.*\.(swift|c|h|m)$'
TEST_PATH_RE='^(Tests|e2e/(src|scenarios|native))/'

# Prints nothing and returns 0 when the commit follows the rule.
follows_rule() {
	local sha="$1" subject changed trailers
	subject="$(git log -1 --format=%s "$sha")"
	grep -Eq '^fix(\(.+\))?!?:' <<< "$subject" || return 0

	changed="$(git -c core.quotePath=false show --format= --name-only "$sha")"
	grep -Eq "$CODE_RE" <<< "$changed" || return 0
	grep -Eq "$TEST_PATH_RE" <<< "$changed" && return 0

	trailers="$(git log -1 --format=%B "$sha" | git interpret-trailers --parse)"
	grep -iEq '^Test-Exempt:[[:space:]]*[^[:space:]]' <<< "$trailers" && return 0
	return 1
}

checked=0
violations=""
# Assigned first: set -e ignores a failure inside a for loop's word list, so
# an unresolvable range would otherwise pass as "0 commits checked".
shas="$(git rev-list --no-merges --reverse "$RANGE")"
for sha in $shas; do
	checked=$((checked + 1))
	if ! follows_rule "$sha"; then
		violations="$violations$sha $(git log -1 --format=%s "$sha")"$'\n'
	fi
done

if [[ -n "$violations" ]]; then
	echo "fix: commits that change app code without a test (or a Test-Exempt: trailer):"
	printf '%s' "$violations" | sed 's/^/  /'
	if [[ -n "${GITHUB_ACTIONS:-}" ]]; then
		printf '%s' "$violations" | while IFS= read -r line; do
			echo "::error::fix commit without a test: $line"
		done
	fi
	exit 1
fi

echo "$checked commit(s) checked, no fix: commit without a test."
