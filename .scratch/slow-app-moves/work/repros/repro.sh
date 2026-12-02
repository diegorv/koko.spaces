#!/bin/bash
# One run: show workspace START, keep Unity's main thread busy through the Unity Pipeline CLI,
# switch to the target workspace as soon as Unity stops answering AX, then record for OBSERVE
# seconds. Usage: repro.sh <run-name> [observe-seconds] [target-ws]
# Env: START (workspace shown first, default 6), BUSY=sleep|reload, BUSY_MS (sleep length, default 8000).
# Needs the probes built next to this script:
#   swiftc -O -o frames frames.swift && swiftc -O -o axprobe axprobe.swift
# Moves windows on the desk: run it only with the owner's go-ahead.
set -u
S="$(cd "$(dirname "$0")" && pwd)"
RUN="$1"; OBSERVE="${2:-40}"; TARGET="${3:-2}"
PROJ=/Users/diegorv/Dev/hobbies/games/Emberwake
OUT=/Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github/tmp/unity-park-timeout-2026-12-02/triage-runs/$RUN
UPID=$(pgrep -f 'Unity.app/Contents/MacOS/Unity ' | head -1)
mkdir -p "$OUT"
now() { python3 -c 'import datetime;print(datetime.datetime.now().strftime("%H:%M:%S.%f")[:-3])'; }
mark() { echo "$(now) $*" | tee -a "$OUT/marks.log"; }

log stream --level debug --style compact --predicate 'subsystem == "dev.diegorv.koko-spaces"' > "$OUT/stream.log" 2>&1 &
P1=$!
"$S/frames" "$UPID" > "$OUT/frames.log" 2>&1 &
P2=$!
"$S/axprobe" "$UPID" > "$OUT/ax.log" 2>&1 &
P3=$!
trap 'kill $P1 $P2 $P3 2>/dev/null' EXIT
python3 -c 'import time;time.sleep(1.0)'

mark "koko switch ${START:-6}"; koko switch "${START:-6}" > /dev/null
python3 -c 'import time;time.sleep(2.0)'
case "${BUSY:-sleep}" in
  sleep) CODE="System.Threading.Thread.Sleep(${BUSY_MS:-8000}); return 0;" ;;
  reload) CODE="UnityEditor.EditorUtility.RequestScriptReload(); return 0;" ;;
esac
mark "unity eval: $CODE"
(cd "$PROJ" && unity command script eval "$CODE" > "$OUT/busy.out" 2>&1; echo "$(now) unity eval returned" >> "$OUT/marks.log") &
# Wait for Unity to stop answering AX (max 30 s).
for i in $(seq 1 600); do
  grep -q NOT-ANSWERING "$OUT/ax.log" && break
  python3 -c 'import time;time.sleep(0.05)'
done
if grep -q NOT-ANSWERING "$OUT/ax.log"; then mark "unity not answering seen"; else mark "unity never stopped answering"; fi
mark "koko switch $TARGET"; koko switch "$TARGET" > /dev/null
mark "koko switch $TARGET returned"
python3 -c "import time;time.sleep($OBSERVE)"
mark "end"
koko state | python3 -c '
import json,sys
s=json.load(sys.stdin)
for d in s["displays"]: print("active WS number:", d["activeWorkspaceNumber"])
for ws in s["workspaces"]:
  for w in ws["windows"]:
    if w["bundleId"].startswith("com.unity3d"): print("unity window", w["key"], "in WS", ws["number"], w["visibility"])
' | tee -a "$OUT/marks.log"
