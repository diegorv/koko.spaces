#!/bin/sh
# Prints the numbers that show the code base's complexity, to compare from one
# MVP to the next: code and test size, the Engine and its coordination state,
# the reducer, the event and effect enums, the largest files and the files the
# most commits changed. It changes nothing and fails on nothing.
#
# Usage: scripts/health.sh
set -eu

cd "$(dirname "$0")/.."

long_file_limit=200
most_changed_count=10

# Prints "<files> files, <lines> lines" for the Swift files the arguments find.
size() {
    files=$(find "$@" -name '*.swift' | wc -l | tr -d ' ')
    lines=$(find "$@" -name '*.swift' -exec cat {} + | wc -l | tr -d ' ')
    echo "$files files, $lines lines"
}

# Counts the cases an enum declares: `case` lines at the declaration's indent
# (4 spaces), with each comma-separated name counted.
cases() {
    file=$(find Sources -name "$1.swift" | head -n 1)
    if [ -z "$file" ]; then
        echo "-"
        return
    fi
    awk '/^    case / {
        line = $0
        while (gsub(/\([^()]*\)/, "", line)) {}
        n += gsub(/,/, ",", line) + 1
    } END { print n + 0 }' "$file"
}

code_lines=$(find Sources -name '*.swift' -exec cat {} + | wc -l | tr -d ' ')
test_lines=$(find Tests -name '*.swift' -exec cat {} + | wc -l | tr -d ' ')

echo "koko health at $(git rev-parse --short HEAD)"
echo
echo "Code:    $(size Sources)"
echo "Tests:   $(size Tests) ($(awk "BEGIN { printf \"%.2f\", $test_lines / $code_lines }") test lines per code line)"
echo "Engine:  $(size Sources/KokoPlatform/Engine)"
# Extensions cannot hold stored properties, so every var of the Engine is in
# Engine.swift. The @ObservationIgnored ones are its coordination state
# (tasks, timers, flags); the others are what the menu observes.
engine_vars='^    (@[A-Za-z]+ )*((package|private|fileprivate|internal)(\([a-z]+\))? )*var '
coordination=$(grep -cE "^    @ObservationIgnored .*var " Sources/KokoPlatform/Engine/Engine.swift || true)
observed=$(grep -E "$engine_vars" Sources/KokoPlatform/Engine/Engine.swift | grep -vc "@ObservationIgnored" || true)
echo "         $coordination coordination vars (tasks, timers, flags), $observed observed vars"
echo "Reducer: $(size Sources/KokoCore -name 'WorkspaceState*') (WorkspaceState*.swift)"
echo "Enums:   Event $(cases Event), PointerEvent $(cases PointerEvent), Effect $(cases Effect) cases"
echo
echo "Largest files:"
find Sources -name '*.swift' -exec wc -l {} + | grep -v ' total$' | sort -rn | head -n 5 | awk '{ printf "  %5d %s\n", $1, $2 }'
echo
echo "Files over $long_file_limit lines:"
long=$(find Sources -name '*.swift' -exec wc -l {} + | grep -v ' total$' | awk -v limit="$long_file_limit" '$1 > limit { printf "  %5d %s\n", $1, $2 }')
echo "${long:-  none}"
echo
# Each Issue lands on main as one squash commit, so a file's commit count is
# close to the number of Issues that changed it: a file most Issues touch
# carries too many responsibilities.
source_commits=$(git log --format=%h -- Sources | wc -l | tr -d ' ')
echo "Most changed files (commits that touched each, of $source_commits that touched Sources):"
git log --format= --name-only -- Sources | grep '\.swift$' | sort | uniq -c | sort -rn |
    while read -r count path; do
        # Files renamed or deleted since keep their old path in the history.
        [ -f "$path" ] && printf "  %5d %s\n" "$count" "$path"
    done | head -n "$most_changed_count"
