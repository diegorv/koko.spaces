#!/bin/sh
# Prints the numbers that show the code base's complexity, to compare from one
# MVP to the next: code, test and comment size, the Engine and its coordination
# state, the reducer and which of its files write each state field, the event
# and effect enums, the largest and the most changed files, and the relay-lite
# runs (time, tokens, review findings, discovery defaults, other Issues named in
# reviews). With --coverage it also builds, runs the tests with code coverage
# and prints line coverage per module, which takes minutes. It changes nothing
# and fails on nothing.
#
# Usage: scripts/health.sh [--coverage]
set -eu

cd "$(dirname "$0")/.."

coverage=false
case "${1:-}" in
    "") ;;
    --coverage) coverage=true ;;
    *)
        echo "usage: $0 [--coverage]" >&2
        exit 2
        ;;
esac

# relay-lite's run log: one JSON line per delivered Issue, for every project.
runs_log="$HOME/.agent-relay-lite/runs.jsonl"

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
find Sources -name '*.swift' -exec cat {} + | awk '{
    line = $0
    sub(/^[ \t]*/, "", line)
    if (line == "") next
    if (line ~ /^\/\/\//) doc++
    else if (line ~ /^\/\//) plain++
    else code++
} END {
    printf "Comments: %d doc (///) and %d plain (//) lines for %d code lines (%.0f per 100 code lines)\n", doc, plain, code, 100 * (doc + plain) / code
}'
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

python3 - "$(pwd)" "$runs_log" <<'PY' || echo "(the state and run sections failed)"
import glob, json, os, re, sys

repo, runs_log = sys.argv[1], sys.argv[2]

# Which reducer files write each stored field of the state and its parts. A
# field many rule files write has no single owner. The count is a text match
# on assignments and mutating calls, so it is approximate.
print("\nState fields and the reducer files that write them (approximate):")
model_files = ["WorkspaceState", "Workspace", "Arrangement", "Member", "TrackedWindow", "Desk"]
fields = []
for name in model_files:
    for path in glob.glob(f"Sources/KokoCore/**/{name}.swift", recursive=True):
        for match in re.finditer(r"^    package var (\w+)[^{\n]*$", open(path).read(), re.M):
            if match.group(1) not in fields:
                fields.append(match.group(1))
rules = {
    os.path.basename(path)[len("WorkspaceState"):-len(".swift")] or "(base)": open(path).read()
    for path in glob.glob("Sources/KokoCore/**/WorkspaceState*.swift", recursive=True)
    if not path.endswith("+Invariants.swift")
}
rows = []
for field in fields:
    write = re.compile(
        # Not a local declaration (`let window = …`), which only shares the name.
        r"(?<![\w.])(?<!let )(?<!var )(?:self\.)?(?:[\w\]\)?]+\.)*" + field
        + r"(?:\[[^\]\n]*\])*(?:\??\.\w+)*\??\s*(?:=(?!=)|\+=|-=)"
        + r"|\b" + field + r"(?:\[[^\]\n]*\])*\??\.(?:removeAll|append|insert|remove|removeValue)\("
    )
    writers = sorted(name for name, text in rules.items() if write.search(text))
    if writers:
        rows.append((len(writers), field, writers))
for count, field, writers in sorted(rows, key=lambda row: (-row[0], row[1])):
    print(f"  {count:2} {field:<16} {' '.join(writers)}")

# Delivered Issues of this repository, from relay-lite's run log.
runs = []
if os.path.exists(runs_log):
    for line in open(runs_log):
        run = json.loads(line)
        if run.get("repo") == repo:
            runs.append(run)
print("\nDelivered Issues (relay-lite run log):")
if not runs:
    print("  none")
else:
    print("  feature                 issue  min    tokens  rounds  first review (blocker/major/minor/nit)")
    for run in runs:
        reviews = run.get("reviews") or []
        first = reviews[0] if reviews else {}
        findings = first.get("findings") or {}
        counts = "/".join(str(findings.get(level, 0)) for level in ("blocker", "major", "minor", "nit"))
        tokens = (run.get("usage") or {}).get("tokens")
        print(f"  {run['feature']:<23} {run['issue']:>5} {run.get('minutes') or 0:>4} {tokens or '-':>9}"
              f"  {len(reviews):>6}  {first.get('verdict', '-')} {counts}")
    minutes = sum(run.get("minutes") or 0 for run in runs)
    print(f"  {len(runs)} Issues, {minutes} minutes, {minutes / len(runs):.0f} per Issue")

# Per Issue work folder: the defaults the build's discovery took on its own
# (nobody reviewed them before the code), and the other Issues its reviews
# name (findings left to or taken from another Issue).
print("\nDiscovery defaults and other Issues named in reviews:")
found = False
for folder in sorted(glob.glob(".scratch/*/work/*/")):
    feature, issue = folder.split("/")[1], folder.split("/")[3]
    defaults = 0
    discovery = os.path.join(folder, "discovery.md")
    if os.path.exists(discovery):
        section = re.search(r"^## Defaults taken\n(.*?)(?=^## |\Z)", open(discovery).read(), re.M | re.S)
        defaults = len(re.findall(r"^- ", section.group(1), re.M)) if section else 0
    named = set()
    for review in glob.glob(os.path.join(folder, "review*.md")):
        named |= {number for number in re.findall(r"Issues? (\d\d)\b", open(review).read()) if number != issue}
    found = True
    print(f"  {feature:<23} {issue}  {defaults:2} defaults  {', '.join(sorted(named)) or '-'}")
if not found:
    print("  none")
PY

if [ "$coverage" = true ]; then
    echo
    echo "Line coverage (swift test --enable-code-coverage):"
    if swift test --enable-code-coverage >/dev/null 2>&1; then
        # SwiftPM's own JSON (`swift test --show-codecov-path`) covers only the
        # first test binary, so the report is exported from all of them.
        bin=$(swift build --show-bin-path)
        set --
        for binary in "$bin"/*.xctest/Contents/MacOS/*; do
            if [ "$#" -eq 0 ]; then set -- "$binary"; else set -- "$@" -object "$binary"; fi
        done
        xcrun llvm-cov export -summary-only -instr-profile "$bin/codecov/default.profdata" "$@" 2>/dev/null |
            python3 -c '
import json, sys
from collections import defaultdict

data = json.load(sys.stdin)["data"][0]
modules = defaultdict(lambda: [0, 0])
for entry in data["files"]:
    path = entry["filename"]
    if "/Sources/" not in path or "/.build/" in path:
        continue
    module = path.split("/Sources/")[1].split("/")[0]
    lines = entry["summary"]["lines"]
    modules[module][0] += lines["covered"]
    modules[module][1] += lines["count"]
covered = sum(c for c, _ in modules.values())
total = sum(t for _, t in modules.values())
for module, (c, t) in sorted(modules.items()):
    print(f"  {module:<14} {100 * c / t:5.1f}%  ({c} of {t} lines)")
label = "all"
print(f"  {label:<14} {100 * covered / total:5.1f}%  ({covered} of {total} lines)")
print("  (only modules a test target links appear; the app target has no tests)")
' || echo "  (could not read the coverage report)"
    else
        echo "  the tests failed; no coverage report"
    fi
fi
