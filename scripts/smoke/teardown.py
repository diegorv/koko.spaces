"""Closes the windows the smoke opened and quits the apps it launched, as
kk.OWNED records them (kk.release); every other window and app, the owner's,
is left as it is. Fails when an app it launched is still running 10 s after
it was asked to quit."""
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kk

gone, quits = kk.release([e["id"] for e in kk.owned()])
for e in gone:
    print(f"closed {e['app']} window {e['id']}" if e["closed"]
          else f"left {e['app']} window {e['id']}: no longer the smoke's, or it did not close")
for app, exited in quits.items():
    kk.check(exited, f"quit {app} (launched by the smoke)")
kk.sleep(4)
print("workspaces:", kk.apps_by_number())
kk.finish()
