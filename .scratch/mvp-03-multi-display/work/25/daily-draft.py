"""The owner's day on two displays, with their real apps.
AW2724HF: workspace 1 (Herdr, VS Code, GitHub Desktop) and 2 (Chrome).
MacBook: workspace 3 (KokoBrain, Claude) and 4 (Spotify). T3 Code waits in 5.
Then: two apps stacked in one zone (accordion-like) with ⌃⌥⌘C, a template
change with apps seated, a divider resize that must survive a switch, and the
Spotify workspace moved from the MacBook to the AW and back.
Never closes Herdr, T3 Code or GitHub Desktop; quits only the apps it launched."""
import sys, json, subprocess, time
sys.path.insert(0, "/Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github/scripts/smoke")
import kk

KEY_C, KEY_B = 8, 11
APP = {  # probe owner -> (AppleScript name, launch command)
    "Herdr": ("Herdr", None),
    "T3 Code (Beta)": ("T3 Code (Beta)", None),
    "GitHub Desktop": ("GitHub Desktop", None),
    "Code": ("Visual Studio Code", ["/Applications/Visual Studio Code.app/Contents/Resources/app/bin/code", "-n"]),
    "Google Chrome": ("Google Chrome", ["open", "-na", "Google Chrome", "--args", "--new-window", "about:blank"]),
    "KokoBrain": ("KokoBrain", ["open", "-a", "KokoBrain"]),
    "Claude": ("Claude", ["open", "-a", "Claude"]),
    "Spotify": ("Spotify", ["open", "-a", "Spotify"]),
}
results = []


def note(ok, label):
    results.append((ok, label))
    print(("PASS  " if ok else "FAIL  ") + label, flush=True)


def info(msg):
    print("      " + msg, flush=True)


def displays():
    sc = kk.screens()
    return next(s for s in sc if s["isMain"]), next(s for s in sc if not s["isMain"])


MB, AW = displays()


def vf(key):
    d = next(d for d in kk.koko_state()["displays"] if d["id"] == key)
    v = d["visibleFrame"]
    return v["x"], v["y"], v["width"], v["height"]


def zone_rects(key):
    n, zones = kk.shown_zones(key)
    x, y, w, h = vf(key)
    return n, [(x + z["x"] * w, y + z["y"] * h, z["width"] * w, z["height"] * h) for z in zones]


def wins(owner, onscreen=True):
    p = kk.probe()
    return [w for w in p["windows"] if w["owner"] == owner and w["layer"] == 0 and w["w"] > 300 and w["h"] > 200
            and (w["onscreen"] or not onscreen)]


def win(owner, onscreen=True):
    ws = wins(owner, onscreen)
    return max(ws, key=lambda w: w["w"] * w["h"]) if ws else None


def rect(w):
    return (w["x"], w["y"], w["w"], w["h"]) if w else None


def close_to(a, b, tol=6):
    return a is not None and b is not None and all(abs(p - q) <= tol for p, q in zip(a, b))


def ws_of(owner):
    return sorted(n for n, apps in kk.apps_by_number().items() if owner in apps)


def activate(owner):
    kk.osa(f'tell application "{APP[owner][0]}" to activate'); kk.sleep(1.2)


def shown():
    return kk.shown_on(MB["key"]), kk.shown_on(AW["key"])


def show(n, d):
    if kk.shown_on(d["key"]) != n:
        kk.switch_and_wait(n, display=d["key"]); kk.sleep(1.2)


def focus_display(d):
    pt = kk.bare_point(d)
    if pt is None:
        w = next((x for x in kk.probe()["windows"] if x["layer"] == 0 and x["onscreen"] and x["w"] > 300
                  and (kk.screen_of(x) or {}).get("key") == d["key"]), None)
        pt = (w["x"] + 40, w["y"] + 6) if w else None
    if pt:
        kk.click(*pt); kk.sleep(0.8)


def send(owner, n):
    activate(owner)
    kk.key(kk.DIGIT[n], kk.SHIFT_MODS); kk.sleep(2)


def template(d, name):
    focus_display(d)
    kk.key(kk.KEY_M); kk.sleep(1.5)
    r = kk.press("Build mode", name); kk.sleep(1.2)
    kk.press("Build mode", "Done"); kk.sleep(1.5)
    return r


# Title-bar spots to grab, as fractions of the width (y offset in points), tried in order.
GRAB = [(0.5, 8), (0.3, 8), (0.7, 8), (0.15, 14), (0.85, 14), (0.5, 20)]


def snap(owner, d, zone_index, label):
    """Drags the app's shown window into a zone of display d and checks it fills the zone."""
    n, zones = zone_rects(d["key"])
    target = zones[zone_index]
    cx, cy = target[0] + target[2] / 2, target[1] + target[3] / 2
    for fx, dy in GRAB:
        w = win(owner)
        if w is None:
            note(False, f"{label}: {owner} has no window on screen"); return None
        activate(owner)
        w = win(owner)
        kk.drag(w["x"] + w["w"] * fx, w["y"] + dy, cx, cy); kk.sleep(2)
        got = rect(win(owner))
        if close_to(got, target):
            note(True, f"{label}: {owner} snapped into zone {zone_index + 1} of workspace {n} {tuple(round(v) for v in target)} (grabbed at {fx:.2f} of its title bar)")
            return got
    note(False, f"{label}: {owner} did not snap into zone {zone_index + 1} {tuple(round(v) for v in target)}; it is at {rect(win(owner))}")
    return None


def invariants(label):
    s = kk.state()
    by_id = {w["id"]: w for w in s["workspaces"]}
    member = {}
    for w in s["workspaces"]:
        for m in w["members"].values():
            if m.get("window") is not None:
                member.setdefault(str(m["window"]), []).append(w.get("number"))
    on = {by_id[v].get("number"): k for k, v in s["desk"]["shown"].items() if v in by_id}
    p = kk.probe(); cg = {w["id"]: w for w in p["windows"] if w["layer"] == 0}
    bad = []
    for key, tw in s["windows"].items():
        pw = cg.get(tw["binding"]["windowID"])
        if pw is None:
            continue
        nums = member.get(key, [])
        if len(nums) != 1:
            bad.append(f"{pw['owner']} in {nums}"); continue
        d = on.get(nums[0])
        vis = [k for k, v in kk.visible_on(pw, p).items() if v and v[0] > 2 and v[1] > 2]
        if d and pw["onscreen"] and (kk.screen_of(pw, p) or {}).get("key") != d:
            bad.append(f"{pw['owner']} in {nums[0]} shown on another display")
        if not d and vis:
            bad.append(f"{pw['owner']} in hidden {nums[0]} visible on {vis}")
    note(not bad, f"{label}: desk consistent {bad or ''}")


launched = []
try:
    # Apps
    for owner, (name, cmd) in APP.items():
        if cmd and not wins(owner, onscreen=False):
            launched.append(owner); subprocess.run(cmd, capture_output=True)
    kk.sleep(8)
    info(f"launched {launched}; desk {shown()}; {kk.apps_by_number()}")
    while len([w for w in kk.state()["workspaces"] if w.get("number")]) < 5:
        focus_display(MB); kk.key(kk.KEY_N); kk.sleep(1.5); kk.plain_key(kk.KEY_RETURN); kk.sleep(1.5)
        kk.plain_key(kk.KEY_ESC); kk.sleep(1)

    # 1. Put every app in its workspace
    plan = {"Herdr": 1, "Code": 1, "GitHub Desktop": 1, "Google Chrome": 2, "KokoBrain": 3, "Claude": 3, "Spotify": 4, "T3 Code (Beta)": 5}
    for owner, n in plan.items():
        if ws_of(owner) != [n]:
            send(owner, n)
        note(ws_of(owner) == [n], f"1. {owner} is in workspace {n}: {ws_of(owner)}")
    show(1, AW); show(3, MB)
    note(shown() == (3, 1), f"1. the MacBook shows 3 and the AW shows 1: {shown()}")
    invariants("1. after placing the apps")

    # 2. Presets: AW 1 = Halves with VS Code and GitHub stacked on the right (accordion-like), AW 2 = Full,
    #    MacBook 3 = Halves, MacBook 4 = Full
    note(template(AW, "Halves") == "pressed", "2. Halves on the AW's workspace 1")
    snap("Herdr", AW, 0, "2. ws1")
    snap("Code", AW, 1, "2. ws1")
    snap("GitHub Desktop", AW, 1, "2. ws1 (stacked)")
    show(2, AW); template(AW, "Full"); snap("Google Chrome", AW, 0, "2. ws2")
    template(MB, "Halves"); snap("KokoBrain", MB, 0, "2. ws3"); snap("Claude", MB, 1, "2. ws3")
    show(4, MB); template(MB, "Full"); snap("Spotify", MB, 0, "2. ws4")
    invariants("2. after the presets")

    # 3. Two workspaces per display: flip each display while the other stays
    for d, a, b in ((AW, 1, 2), (MB, 3, 4)):
        other = MB if d is AW else AW
        keep = kk.shown_on(other["key"])
        focus_display(d)
        for n in (a, b, a):
            kk.key(kk.DIGIT[n]); kk.sleep(1.8)
            note(kk.shown_on(d["key"]) == n and kk.shown_on(other["key"]) == keep,
                 f"3. ⌃⌥⌘{n} on {d['name'][:8]} shows {n} there and leaves the other display on {keep}: {shown()}")
    invariants("3. after flipping both displays")

    # 4. Accordion-like: VS Code and GitHub Desktop share the AW's right half; ⌃⌥⌘C brings the other forward
    show(1, AW)
    n, zones = zone_rects(AW["key"])
    right = zones[1]
    pair = [o for o in ("Code", "GitHub Desktop") if close_to(rect(win(o)), right)]
    note(len(pair) == 2, f"4. VS Code and GitHub Desktop both fill the AW's right half: {pair}")
    def front_of_pair():
        for w in kk.probe()["windows"]:
            if w["layer"] == 0 and w["onscreen"] and w["owner"] in ("Code", "GitHub Desktop") and close_to(rect(w), right):
                return w["owner"]
    first = front_of_pair()
    activate(first)
    kk.key(KEY_C); kk.sleep(1.5); second = front_of_pair()
    kk.key(KEY_C); kk.sleep(1.5); third = front_of_pair()
    note(first and second and second != first and third == first,
         f"4. ⌃⌥⌘C alternates the stacked pair: {first} -> {second} -> {third}")
    note(close_to(rect(win("Herdr")), zones[0]), f"4. Herdr keeps the left half: {rect(win('Herdr'))}")

    # 5. Change the arrangement with apps seated (MacBook, workspace 3: KokoBrain left, Claude right)
    show(3, MB)
    _, z = zone_rects(MB["key"])
    before = {"KokoBrain": rect(win("KokoBrain")), "Claude": rect(win("Claude"))}
    template(MB, "60 / 40"); _, z6 = zone_rects(MB["key"])
    note(close_to(rect(win("KokoBrain")), z6[0]) and close_to(rect(win("Claude")), z6[1]),
         f"5. Halves -> 60/40: KokoBrain takes the 60 side, Claude the 40 side: {rect(win('KokoBrain'))}, {rect(win('Claude'))}")
    template(MB, "Full"); _, zf = zone_rects(MB["key"])
    note(close_to(rect(win("KokoBrain")), zf[0]) and close_to(rect(win("Claude")), zf[0]),
         "5. -> Full: both fill the display, stacked")
    template(MB, "Halves"); _, zh = zone_rects(MB["key"])
    kb, cl = rect(win("KokoBrain")), rect(win("Claude"))
    note(close_to(kb, zh[0]) and close_to(cl, zh[1]),
         f"5. Full -> Halves: KokoBrain back on the left and Claude on the right (as before Full): KokoBrain {kb}, Claude {cl}")
    if not (close_to(kb, zh[0]) and close_to(cl, zh[1])):
        snap("KokoBrain", MB, 0, "5. re-seat"); snap("Claude", MB, 1, "5. re-seat")

    # 6. Resize the sides and keep the sizes through a switch
    _, zh = zone_rects(MB["key"])
    kb = win("KokoBrain"); x = kb["x"] + kb["w"]; y = kb["y"] + kb["h"] / 2
    kk.drag(x - 1, y, x + 179, y); kk.sleep(2)
    kb1, cl1 = rect(win("KokoBrain")), rect(win("Claude"))
    note(kb1 and cl1 and kb1[2] > zh[0][2] + 120 and cl1[2] < zh[1][2] - 120 and abs(kb1[0] + kb1[2] - cl1[0]) <= 4,
         f"6. the divider moved 180 pt: KokoBrain {kb1}, Claude {cl1}")
    focus_display(MB); kk.key(kk.DIGIT[4]); kk.sleep(1.8); kk.key(kk.DIGIT[3]); kk.sleep(2)
    note(close_to(rect(win("KokoBrain")), kb1) and close_to(rect(win("Claude")), cl1),
         f"6. after ⌃⌥⌘4 and ⌃⌥⌘3 the sizes stay: {rect(win('KokoBrain'))}, {rect(win('Claude'))}")

    # 7. The Spotify workspace moves from the MacBook to the AW and back
    show(4, MB)
    sp = rect(win("Spotify"))
    focus_display(MB); kk.key(kk.DIGIT[3]); kk.sleep(1.8)          # the MacBook lets 4 go
    focus_display(AW); kk.key(kk.DIGIT[4]); kk.sleep(2.2)          # the AW takes it
    _, za = zone_rects(AW["key"])
    note(shown() == (3, 4) and close_to(rect(win("Spotify")), za[0]),
         f"7. workspace 4 now on the AW with Spotify filling it: desk {shown()}, Spotify {rect(win('Spotify'))}")
    focus_display(AW); kk.key(kk.DIGIT[1]); kk.sleep(1.8)
    focus_display(MB); kk.key(kk.DIGIT[4]); kk.sleep(2.2)
    note(shown() == (4, 1) and close_to(rect(win("Spotify")), sp),
         f"7. and back on the MacBook as before: desk {shown()}, Spotify {rect(win('Spotify'))}")
    invariants("7. at the end")
finally:
    fails = [l for ok, l in results if not ok]
    print(f"\n{len(results) - len(fails)} passed, {len(fails)} failed", flush=True)
    with open(__file__.replace(".py", "-result.json"), "w") as f:
        json.dump({"launched": launched, "results": results}, f, indent=1)
