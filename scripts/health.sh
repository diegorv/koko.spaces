#!/bin/sh
# Prints the numbers that show the code base's complexity, to compare from one
# MVP to the next: code, test and comment size, the Engine and its coordination
# state, the reducer and which of its files write each state field, the event
# and effect enums, the largest and the most changed files, function
# complexity, hotspots and duplicated code (Lizard, when installed), the
# folders and files that change in the same commits, and the relay-lite runs
# (time, tokens, review findings, discovery defaults, other Issues named in
# reviews). With --coverage it also builds, runs the tests with code coverage
# and prints line coverage per module, which takes minutes. With --unused it
# builds an index store and lists the code Periphery finds unused. With
# --coupling it builds the index store and scripts/coupling, prints which
# folders use which and the cycles between them, and writes Graphviz graphs to
# .build/coupling: all folders, and one per cycle (SVGs when dot is
# installed). It changes nothing in the sources and fails on nothing.
#
# Usage: scripts/health.sh [--coverage] [--unused] [--coupling]
set -eu

cd "$(dirname "$0")/.."

coverage=false
unused=false
coupling=false
for argument in "$@"; do
    case "$argument" in
        --coverage) coverage=true ;;
        --unused) unused=true ;;
        --coupling) coupling=true ;;
        *)
            echo "usage: $0 [--coverage] [--unused] [--coupling]" >&2
            exit 2
            ;;
    esac
done

# relay-lite's run log: one JSON line per delivered Issue, for every project.
runs_log="$HOME/.agent-relay-lite/runs.jsonl"

long_file_limit=200
most_changed_count=10
# Cyclomatic complexity above which a function is listed. Lizard's own warning
# threshold is 15; 10 is the usual "worth splitting" mark.
complexity_limit=10
hotspot_count=10
duplicated_file_count=10
co_change_count=10
# Commits that touched more Sources files than this are left out of the
# co-change counts: a sweeping change pairs every file with every other.
co_change_max_files=30
co_change_min_commits=5
coupling_count=10

# SwiftPM's default build system writes no index store, so the native one
# builds into its own scratch folder, which leaves .build/debug alone.
index_scratch=.build/periphery
index_built=false

# Builds the index store, once for --unused and --coupling together.
build_index() {
    if [ "$index_built" = false ]; then
        swift build --build-tests --build-system native --enable-index-store --scratch-path "$index_scratch" >/dev/null 2>&1 || return 1
        index_built=true
    fi
}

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

echo
echo "Function complexity (Lizard; CCN is cyclomatic complexity, NLOC lines of code without comments):"
if command -v lizard >/dev/null; then
    # CSV columns: NLOC, CCN, tokens, parameters, length, location, file, function, ...
    lizard -l swift --csv Sources 2>/dev/null | python3 -c '
import csv, sys

limit = int(sys.argv[1])
# (CCN, NLOC, function, file, line)
functions = [(int(row[1]), int(row[0]), row[7], row[6], int(row[9])) for row in csv.reader(sys.stdin)]
if not functions:
    print("  no functions found")
    sys.exit()
count = len(functions)
average_ccn = sum(f[0] for f in functions) / count
average_nloc = sum(f[1] for f in functions) / count
print(f"  {count} functions, average CCN {average_ccn:.1f}, average NLOC {average_nloc:.1f}")
over = sorted((f for f in functions if f[0] > limit), key=lambda f: (-f[0], -f[1]))
print(f"  {len(over)} functions over CCN {limit}:")
for ccn, nloc, name, path, line in over:
    print(f"  {ccn:5} CCN {nloc:4} NLOC  {name} ({path}:{line})")
' "$complexity_limit" || echo "  (could not read the Lizard report)"
else
    echo "  lizard not installed (brew install lizard-analyzer)"
fi

echo
# A complex file that few Issues touch costs little; one that most Issues
# change is where the next change costs most. Like the most changed list, it
# misses the commits made under a file's old path.
echo "Hotspots (commits that touched the file x total CCN of its functions):"
if command -v lizard >/dev/null; then
    lizard -l swift --csv Sources 2>/dev/null | python3 -c '
import collections, csv, subprocess, sys

count = int(sys.argv[1])
ccn = collections.Counter()
for row in csv.reader(sys.stdin):
    ccn[row[6]] += int(row[1])
log = subprocess.run(["git", "log", "--format=", "--name-only", "--", "Sources"],
                     capture_output=True, text=True, check=True).stdout
commits = collections.Counter(line for line in log.splitlines() if line.endswith(".swift"))
for path in sorted(ccn, key=lambda p: -commits[p] * ccn[p])[:count]:
    print(f"  {commits[path] * ccn[path]:6} = {commits[path]:3} commits x {ccn[path]:4} CCN  {path}")
' "$hotspot_count" || echo "  (could not read the Lizard report)"
else
    echo "  lizard not installed (brew install lizard-analyzer)"
fi

echo
# Lizard renames identifiers and literals before comparing, so a copy with
# other names still counts. Its blocks overlap a lot, so they are folded into
# the lines of each file that some block covers.
echo "Duplicated code (Lizard -Eduplicate; renamed copies count):"
if command -v lizard >/dev/null; then
    lizard -Eduplicate -l swift Sources 2>/dev/null | python3 -c '
import collections, re, sys

count = int(sys.argv[1])
text = sys.stdin.read()
lines = collections.defaultdict(set)
others = collections.defaultdict(set)
for block in re.findall(r"^Duplicate block:\n-+\n(.*?)\n\^+$", text, re.M | re.S):
    copies = [(path, int(start), int(end)) for path, start, end in re.findall(r"^(.+):(\d+) ~ (\d+)$", block, re.M)]
    paths = [path for path, _, _ in copies]
    for path, start, end in copies:
        lines[path].update(range(start, end + 1))
        others[path].update("this file" if p == path else p.rsplit("/", 1)[-1]
                            for p in set(paths) if p != path or paths.count(p) > 1)
rate = re.search(r"^Total duplicate rate: (.*)$", text, re.M)
if not rate:
    sys.exit(1)
print(f"  {rate.group(1)} of the tokens are in a duplicated block, in {len(lines)} files")
for path in sorted(lines, key=lambda p: -len(lines[p]))[:count]:
    total = sum(1 for _ in open(path))
    where = ", ".join(sorted(others[path]))
    print(f"  {len(lines[path]):5} of {total:4} lines  {path}  (copies in {where})")
' "$duplicated_file_count" || echo "  (could not read the Lizard report)"
else
    echo "  lizard not installed (brew install lizard-analyzer)"
fi

echo
# Two places that change in the same commits are coupled even when neither
# names the other. The percentage is the shared commits over the average of
# the two commit counts. Paths renamed or deleted since are left out.
echo "Change together (commits of at most $co_change_max_files Sources files, pairs with $co_change_min_commits or more):"
git log --format=@%h --name-only -- Sources | python3 -c '
import collections, itertools, os, sys

count, max_files, min_commits = (int(a) for a in sys.argv[1:4])

def folder(path):
    parts = path.split("/")
    return "/".join(parts[1:3]) if len(parts) > 3 else parts[1]

commits = []
for line in sys.stdin:
    line = line.strip()
    if line.startswith("@"):
        commits.append([])
    elif line.endswith(".swift") and os.path.exists(line):
        commits[-1].append(line)
commits = [files for files in commits if 0 < len(files) <= max_files]
for label, key, across_folders in (("Folders", folder, False), ("Files in different folders", lambda p: p, True)):
    changes, shared = collections.Counter(), collections.Counter()
    for files in commits:
        items = sorted(set(key(path) for path in files))
        changes.update(items)
        for a, b in itertools.combinations(items, 2):
            if not across_folders or folder(a) != folder(b):
                shared[a, b] += 1
    pairs = [(n, 2 * n / (changes[a] + changes[b]), a, b) for (a, b), n in shared.items() if n >= min_commits]
    print(f"  {label}:")
    for n, degree, a, b in sorted(pairs, key=lambda p: (-p[1], -p[0]))[:count]:
        print(f"  {n:5} commits {100 * degree:3.0f}%  {a} <-> {b}")
' "$co_change_count" "$co_change_max_files" "$co_change_min_commits" || echo "  (could not read the git log)"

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

if [ "$unused" = true ]; then
    echo
    echo "Unused code (Periphery; assign-only means written but never read):"
    if ! command -v periphery >/dev/null; then
        echo "  periphery not installed (brew install periphery)"
    else
        if build_index; then
            periphery scan --skip-build --index-store-path "$index_scratch/debug/index/store" --format csv \
                --relative-results --quiet --disable-update-check 2>/dev/null | python3 -c '
import csv, sys

# Columns: kind, name, modifiers, attributes, accessibility, ids, location, hints
rows = list(csv.reader(sys.stdin))[1:]
sources = [row for row in rows if row[6].startswith("Sources/")]
for kind, name, location, hint in sorted((r[0], r[1], r[6], r[7]) for r in sources):
    print(f"  {hint:<20} {kind:<26} {name} ({location})")
print(f"  {len(sources)} in Sources, {len(rows) - len(sources)} in Tests")
' || echo "  (could not read the Periphery report)"
        else
            echo "  the index build failed; no report"
        fi
    fi
fi

if [ "$coupling" = true ]; then
    echo
    echo "Folder dependencies (compiler index: references from the files of one folder to symbols another folder defines):"
    if ! build_index; then
        echo "  the index build failed; no report"
    elif ! swift build -c release --package-path scripts/coupling >/dev/null 2>&1; then
        echo "  scripts/coupling did not build; no report"
    else
        library="$(dirname "$(xcrun --find swift)")/../lib/libIndexStore.dylib"
        graphs=.build/coupling
        rm -rf "$graphs"
        if scripts/coupling/.build/release/coupling "$library" "$index_scratch/debug/index/store" "$(pwd)/Sources" | python3 -c '
import collections, math, os, sys

count, graphs = int(sys.argv[1]), sys.argv[2]

def folder(path):
    parts = path.split("/")
    return "/".join(parts[1:3]) if len(parts) > 3 else parts[1]

# The index store keeps the records of files deleted since, so only paths
# that still exist count.
refs = collections.Counter()
for line in sys.stdin:
    source, target, n = line.rstrip("\n").split("\t")
    if os.path.exists(source) and os.path.exists(target) and folder(source) != folder(target):
        refs[folder(source), folder(target)] += int(n)
if not refs:
    sys.exit(1)
folders = sorted({f for edge in refs for f in edge})
uses, used_by = collections.defaultdict(set), collections.defaultdict(set)
for a, b in refs:
    uses[a].add(b)
    used_by[b].add(a)
print(f"  {len(folders)} folders, {len(refs)} dependencies between them, {sum(refs.values())} references")
print("  Strongest:")
for (a, b), n in refs.most_common(count):
    print(f"  {n:6} refs  {a} -> {b}")

# Instability near 0: many folders lean on it, so a change ripples out. Near
# 1: it leans on others and nothing leans on it, so it is cheap to change.
print("  Most connected (in: folders that use it, out: folders it uses, instability = out / (in + out)):")
for f in sorted(folders, key=lambda f: -(len(used_by[f]) + len(uses[f])))[:count]:
    i, o = len(used_by[f]), len(uses[f])
    print(f"  {i:4} in {o:4} out  {o / (i + o):4.2f}  {f}")

# Tarjan: folders that reach each other form a cycle, and none of them can
# become a module of its own until the cycle is cut.
order, low, stack, on_stack, cycles = {}, {}, [], set(), []
def visit(v):
    order[v] = low[v] = len(order)
    stack.append(v)
    on_stack.add(v)
    for w in sorted(uses[v]):
        if w not in order:
            visit(w)
            low[v] = min(low[v], low[w])
        elif w in on_stack:
            low[v] = min(low[v], order[w])
    if low[v] == order[v]:
        component = []
        while True:
            w = stack.pop()
            on_stack.discard(w)
            component.append(w)
            if w == v:
                break
        if len(component) > 1:
            cycles.append(sorted(component))
for f in folders:
    if f not in order:
        visit(f)
cycles.sort(key=len, reverse=True)
cycle_of = {}
print(f"  Cycles: {len(cycles)} (each with its weakest edges, the cheapest to cut)")
for number, component in enumerate(cycles, 1):
    members = set(component)
    edges = sorted((n, a, b) for (a, b), n in refs.items() if a in members and b in members)
    for f in component:
        cycle_of[f] = number
    names = ", ".join(component)
    print(f"  {number}. {len(component)} folders, {len(edges)} edges: {names}")
    for n, a, b in edges[:count]:
        print(f"  {n:6} refs  {a} -> {b}")

# The graph of every folder is too dense to read; one graph per cycle shows
# the edges a split would have to cut.
def write_dot(path, nodes):
    with open(path, "w") as dot:
        # Without newrank, dot stops with "trouble in init_rank" on this many
        # edges between clusters.
        dot.write("digraph coupling {\n  newrank=true;\n  rankdir=LR;\n  node [shape=box, fontsize=10];\n")
        for module in sorted({f.split("/")[0] for f in nodes}):
            dot.write(f"  subgraph \"cluster_{module}\" {{\n    label=\"{module}\";\n")
            for f in sorted(nodes):
                if f.split("/")[0] == module:
                    name = f.rsplit("/", 1)[-1]
                    dot.write(f"    \"{f}\" [label=\"{name}\"];\n")
            dot.write("  }\n")
        for (a, b), n in sorted(refs.items()):
            if a in nodes and b in nodes:
                color = "red" if a in cycle_of and cycle_of[a] == cycle_of.get(b) else "gray40"
                dot.write(f"  \"{a}\" -> \"{b}\" [label=\"{n}\", penwidth={1 + math.log10(n):.1f}, color={color}];\n")
        dot.write("}\n")

os.makedirs(graphs, exist_ok=True)
write_dot(os.path.join(graphs, "folders.dot"), set(folders))
for number, component in enumerate(cycles, 1):
    write_dot(os.path.join(graphs, f"cycle-{number}.dot"), set(component))
' "$coupling_count" "$graphs"; then
            if command -v dot >/dev/null; then
                for graph in "$graphs"/*.dot; do
                    dot -Tsvg "$graph" -o "${graph%.dot}.svg" || echo "  dot could not draw $graph"
                done
                echo "  Graphs: $graphs/folders.svg and one cycle-N.svg per cycle (red edges are in a cycle)"
            else
                echo "  Graphs: $graphs/*.dot (brew install graphviz to get SVGs)"
            fi
        else
            echo "  (could not read the coupling report)"
        fi
    fi
fi
