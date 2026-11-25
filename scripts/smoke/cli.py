"""Drives the installed `koko` command on the main display and checks each
reply against the desk: ping answers and state is live, a switch to OTHER
and back parks and restores setup's windows, an unknown workspace exits 3,
--dry-run moves nothing, a stale --if-rev exits 5, and new, rename,
delete --yes, template, send --window and zone --window each do what their
reply says. It uses only setup's doc and free windows (kk.role: a Terminal
and a Chrome window in HOME) and a workspace it creates, "smoke cli", so the
owner's layouts stay as they are; no template goes on HOME, OTHER or EMPTY.
It moves real windows: run `scripts/smoke.sh setup` first, with HOME shown
on the main display, and run it when the Mac is not in use. zone records
seats in settings.json, so the file is restored byte for byte at the end
(removed when it did not exist), also after a failed check, and koko is
relaunched to read it."""
import json, os, subprocess, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kk

DOC_APP, DOC = kk.role("doc")
FREE_APP, FREE = kk.role("free")
HOME, OTHER, _ = kk.roles()
CLI = next(p for p in kk.KOKO_CLI if os.path.exists(p))
MAIN = kk.main_key()
NAME, RENAMED = "smoke cli", "smoke cli renamed"


def koko(*args):
    """(exit status, parsed stdout or None) of the installed koko."""
    r = subprocess.run([CLI, *args], capture_output=True, text=True)
    try:
        return r.returncode, json.loads(r.stdout) if r.stdout.strip() else None
    except ValueError:
        return r.returncode, None


def desk():
    return koko("state")[1]


def workspace(d, wid):
    return next((w for w in d["workspaces"] if w["id"] == wid), None)


def id_of(number, d):
    return next(w["id"] for w in d["workspaces"] if w["number"] == number)


def shown_on_main(d=None):
    """The id of the workspace koko state says the main display shows."""
    d = d or desk()
    return next(x["activeWorkspace"] for x in d["displays"] if x["id"] == MAIN)


def key_of(window_id):
    """The koko state key of the window with this CoreGraphics id, through
    state.json's windows map as kk.workspace_of reads it, or None."""
    return next((int(k) for k, w in kk.state()["windows"].items() if w["binding"]["windowID"] == window_id), None)


def window_in(d, key):
    """(workspace, window) of koko state's window with this key, or (None, None)."""
    for w in d["workspaces"]:
        for win in w["windows"]:
            if win["key"] == key:
                return w, win
    return None, None


def ok_reply(code, reply, label):
    kk.check(code == 0 and reply is not None and reply.get("ok") is True, f"{label}: exit {code}, {reply}")
    return reply or {}


# ping and state come first: they change nothing.
code, ping = koko("ping")
kk.check(code == 0 and ping and ping.get("ok") and ping.get("trust") == "trusted" and ping.get("ready") is True,
         f"koko ping answers, trusted and ready: exit {code}, {ping}")
start = desk()
kk.check(start is not None and start["source"] == "live", f"koko state is live: {start and start['source']}")
if kk.failures:
    kk.finish()
HOME_ID, OTHER_ID = id_of(HOME, start), id_of(OTHER, start)
if shown_on_main(start) != HOME_ID:
    print(f"the main display does not show HOME (workspace {HOME}): run scripts/smoke.sh setup and switch the "
          "main display to HOME first")
    raise SystemExit(2)
DOC_KEY = key_of(DOC)
kk.check(DOC_KEY is not None and window_in(start, DOC_KEY)[1] is not None,
         f"{DOC_APP} window {DOC} is in koko state as key {DOC_KEY}")
if kk.failures:
    kk.finish()

backup = None
try:
    with open(kk.SETTINGS, "rb") as f:
        backup = f.read()
except FileNotFoundError:
    pass
new_id = None
try:
    # A switch to OTHER and back moves the desk.
    r = ok_reply(*koko("switch", str(OTHER), "--display", "main", "--json"), f"switch {OTHER}")
    kk.check(r.get("changed") is True and r.get("display") == MAIN, f"switch {OTHER} changed the main display: {r}")
    kk.check(kk.wait(lambda: shown_on_main() == OTHER_ID and {DOC, FREE} <= kk.parked_window_ids()),
             f"the main display shows {OTHER}, and {DOC_APP} and {FREE_APP} are parked")
    r = ok_reply(*koko("switch", str(HOME), "--display", "main", "--json"), f"switch {HOME}")
    kk.check(kk.wait(lambda: shown_on_main() == HOME_ID and not {DOC, FREE} & kk.parked_window_ids()
                     and kk.frame(DOC) is not None and kk.frame(FREE) is not None),
             f"the main display shows {HOME} again, with {DOC_APP} and {FREE_APP} on screen")

    # An unknown workspace exits 3.
    names = {w["name"].lower() for w in desk()["workspaces"]}
    unknown = next(n for n in (f"no such workspace {i}" for i in range(100)) if n not in names)
    code, r = koko("switch", unknown, "--display", "main", "--json")
    kk.check(code == 3 and r and r["error"]["code"] == "no_such_workspace",
             f"switch {unknown!r} exits 3 with no_such_workspace: exit {code}, {r}")

    # --dry-run moves nothing.
    before = desk()
    r = ok_reply(*koko("switch", str(OTHER), "--display", "main", "--dry-run", "--json"), f"dry-run switch {OTHER}")
    kk.check(r.get("changed") is True and r.get("dryRun") is True, f"the dry run says it would change: {r}")
    kk.sleep(1)
    after = desk()
    kk.check(shown_on_main(after) == shown_on_main(before) and after["revision"] == before["revision"]
             and DOC not in kk.parked_window_ids(),
             f"after the dry run the main display still shows {HOME} at revision {before['revision']}: "
             f"{shown_on_main(after)}, {after['revision']}")

    # A stale --if-rev exits 5.
    stale = desk()["revision"]
    r = ok_reply(*koko("switch", str(OTHER), "--display", "main", "--json"), f"switch {OTHER}")
    kk.check(r.get("revision") not in (None, stale), f"the switch moved the revision from {stale}: {r}")
    code, r = koko("switch", str(HOME), "--display", "main", "--if-rev", stale, "--json")
    kk.check(code == 5 and r and r["error"]["code"] == "revision_conflict",
             f"switch {HOME} --if-rev {stale} exits 5 with revision_conflict: exit {code}, {r}")
    ok_reply(*koko("switch", str(HOME), "--display", "main", "--json"), f"switch {HOME}")
    kk.check(kk.wait(lambda: shown_on_main() == HOME_ID), f"the main display shows {HOME} again")

    # new shows a workspace of its own on the main display.
    r = ok_reply(*koko("new", "--name", NAME, "--display", "main", "--json"), f"new --name {NAME!r}")
    new_id = (r.get("workspace") or {}).get("id")
    kk.check(new_id is not None and r["workspace"]["name"] == NAME and r.get("display") == MAIN,
             f"new names workspace {new_id} {NAME!r} on the main display: {r}")
    if new_id is None:
        kk.finish()
    selector = f"id:{new_id}"
    kk.check(kk.wait(lambda: shown_on_main() == new_id), f"the main display shows the new workspace {new_id}")

    # rename.
    r = ok_reply(*koko("rename", selector, RENAMED, "--json"), f"rename {selector}")
    kk.check(r.get("changed") is True and (workspace(desk(), new_id) or {}).get("name") == RENAMED,
             f"workspace {new_id} is named {RENAMED!r}: {r}")

    # template on the new workspace only. new starts it with Halves' zones, so
    # the check applies "60 / 40", whose two zones keep zone 2 for zone --window.
    tmpl = next(t for t in json.loads(subprocess.run([CLI, "templates"], capture_output=True, text=True,
                                                     check=True).stdout) if t["name"] == "60 / 40")
    old_ids = {z["id"] for z in (workspace(desk(), new_id) or {}).get("zones", [])}
    r = ok_reply(*koko("template", "60 / 40", "--workspace", selector, "--json"), "template '60 / 40'")
    kk.check(r.get("display") == MAIN and (r.get("acted", {}).get("workspace") or {}).get("id") == new_id
             and "Zone ids changed; read koko state again." in r.get("messages", []),
             f"template '60 / 40' acts on workspace {new_id}, shown on the main display, and says the zone ids changed: {r}")
    def shape(zs):
        return [tuple(round(z[k], 6) for k in ("x", "y", "width", "height")) for z in zs]
    zones = (workspace(desk(), new_id) or {}).get("zones", [])
    kk.check(shape(zones) == shape(tmpl["zones"]),
             f"workspace {new_id} has the zones of '60 / 40': {zones}")
    kk.check(old_ids and not old_ids & {z["id"] for z in zones},
             f"none of workspace {new_id}'s zone ids {sorted(old_ids)} survive the template: {zones}")

    # send --window brings doc into the shown new workspace.
    r = ok_reply(*koko("send", selector, "--window", str(DOC_KEY), "--json"), f"send {selector} --window {DOC_KEY}")
    kk.check(r.get("changed") is True and r.get("display") == MAIN, f"the send lands on the main display: {r}")
    kk.check((window_in(desk(), DOC_KEY)[0] or {}).get("id") == new_id,
             f"{DOC_APP} window {DOC_KEY} is in workspace {new_id}")
    kk.check(kk.wait(lambda: kk.frame(DOC) is not None and DOC not in kk.parked_window_ids()),
             f"{DOC_APP} window {DOC} shows on the main display")

    # zone --window puts doc in zone 2.
    r = ok_reply(*koko("zone", "2", "--window", str(DOC_KEY), "--json"), f"zone 2 --window {DOC_KEY}")
    kk.check(r.get("display") == MAIN, f"the zone acts on the main display: {r}")
    d = desk()
    zone2 = next((z for z in workspace(d, new_id)["zones"] if z["number"] == 2), None)
    _, win = window_in(d, DOC_KEY)
    kk.check(zone2 is not None and win is not None and win["placement"] == "zone" and win["zone"] == zone2["id"],
             f"{DOC_APP} window {DOC_KEY} is placed in zone 2 ({zone2 and zone2['id']}): {win}")
    v = kk.main_screen()["visible"]
    if zone2 is not None:
        x, w = v["x"] + zone2["x"] * v["w"], zone2["width"] * v["w"]
        kk.check(kk.wait(lambda: (f := kk.frame(DOC)) is not None and abs(f[0] - x) <= 4 and abs(f[2] - w) <= 8),
                 f"{DOC_APP} window {DOC} lands in zone 2 at x {x}, width {w}: {kk.frame(DOC)}")
finally:
    try:
        if new_id is not None:
            # doc goes back to HOME, then the new workspace goes; HOME is the
            # main display's previous workspace, so it shows again.
            ok_reply(*koko("send", str(HOME), "--window", str(DOC_KEY), "--json"), f"send {HOME} --window {DOC_KEY}")
            r = ok_reply(*koko("delete", f"id:{new_id}", "--yes", "--display", "main", "--json"),
                         f"delete id:{new_id} --yes")
            kk.check(r.get("changed") is True and workspace(desk(), new_id) is None,
                     f"workspace {new_id} is gone: {r}")
            kk.check(kk.wait(lambda: shown_on_main() == HOME_ID), f"the main display shows {HOME} again")
            kk.check((window_in(desk(), DOC_KEY)[0] or {}).get("id") == HOME_ID,
                     f"{DOC_APP} window {DOC_KEY} is back in {HOME}")
    finally:
        # koko keeps the settings in memory and writes them back on its next
        # settings write, so it is relaunched to read the restored file. The
        # sleep lets a settings write still in flight land before the restore.
        kk.sleep(1)
        if backup is not None:
            with open(kk.SETTINGS, "wb") as f:
                f.write(backup)
        else:
            try:
                os.remove(kk.SETTINGS)
            except FileNotFoundError:
                pass
        kk.check(kk.relaunch(), "koko quits and launches again to read the restored settings")
        if backup is not None:
            with open(kk.SETTINGS, "rb") as f:
                kk.check(f.read() == backup, "settings.json is restored byte for byte")
kk.finish()
