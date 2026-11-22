"""Human-driven: one unplug and replug of the second display (with --lid, one
close and open of the MacBook's lid, so the other display becomes main).
Start in arrangement A: --lid takes the main display at the start to be the
MacBook's.
It says what to do and waits for the screens to change. Before, between and
after, desk_check passes, no tracked window is lost and every parked window
shows on no display. Until display changes keep each display's workspace,
the second display's windows park on the unplug or lid close and stay
parked, in a hidden workspace, after the replug or lid open. Then koko's log since the start must hold no
"effect not carried out" line but the known Calculator restore one (a
fixed-size window, MVP 02 Issue 03)."""
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kk
import re, subprocess, time

LID = "--lid" in sys.argv[1:]
TIMEOUT = 180
KNOWN = re.compile(r"effect not carried out: restore of window \d+ \(com\.apple\.calculator\)")
start = time.strftime("%Y-%m-%d %H:%M:%S")
tracked = kk.tracked_window_ids()


def screen_names():
    return [s["name"] for s in kk.probe()["screens"]]


def assert_desk(label):
    kk.sleep(4)
    desk_check = os.path.join(os.path.dirname(os.path.abspath(__file__)), "desk_check.py")
    ran = subprocess.run([sys.executable, "-I", desk_check])
    kk.check(ran.returncode == 0, f"{label}: desk_check passes")
    lost = tracked - kk.tracked_window_ids()
    kk.check(not lost, f"{label}: no tracked window lost {sorted(lost)}")
    p = kk.probe()
    parked = kk.parked_window_ids()
    showing = [w["id"] for w in p["windows"]
               if w["id"] in parked and w["onscreen"]
               and any(v and v[0] > 2 and v[1] > 2 for v in kk.visible_on(w, p).values())]
    kk.check(not showing, f"{label}: every parked window shows on no display {showing}")


def wait_for(prompt, changed):
    print(f"\n>>> {prompt}")
    ok = kk.wait(lambda: changed(screen_names()), timeout=TIMEOUT, step=0.5)
    kk.check(ok, f"{prompt} (seen within {TIMEOUT} s): {screen_names()}")
    return ok


before = screen_names()
kk.check(len(before) == 2, f"two displays connected: {before}")
assert_desk("before")
if LID:
    macbook = kk.main_screen()["name"]
    print(f"\n>>> Start in arrangement A: {macbook} must be the MacBook's display (Ctrl-C to stop if not)")
    gone = wait_for("Close the MacBook's lid", lambda names: macbook not in names)
    if gone:
        assert_desk("lid closed")
    if wait_for("Open the MacBook's lid", lambda names: macbook in names and len(names) == len(before)):
        assert_desk("lid open")
else:
    if wait_for("Unplug the second display", lambda names: len(names) < len(before)):
        assert_desk("unplugged")
    if wait_for("Plug the second display back in", lambda names: len(names) == len(before)):
        assert_desk("replugged")

log = subprocess.run(["/usr/bin/log", "show", "--predicate", 'subsystem == "dev.diegorv.koko-spaces"', "--start", start],
                     capture_output=True, text=True).stdout
failed = [line for line in log.splitlines() if "effect not carried out" in line and not KNOWN.search(line)]
for line in failed:
    print("  ", line)
kk.check(not failed, f"no effect failed since {start} but the known Calculator restore")
kk.finish()
