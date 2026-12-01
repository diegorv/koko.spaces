// Every path the safety modules touch, from one injected home folder and Applications folder (the
// real ones are `os.homedir()` and /Applications; the self-tests pass temp folders), so no test can
// reach the owner's real files.
import { join } from "node:path";

export const kokoBundleId = "dev.diegorv.koko-spaces";

export type Paths = {
  home: string;
  /** state.json, settings.json, snapshot.json and `socket/koko.sock`. */
  kokoFolder: string;
  kokoSocket: string;
  kokoApp: string;
  kokoBinary: string;
  kokoCli: string;
  e2eRoot: string;
  /** Exists only while a run holds the desk, or after a crash. */
  pending: string;
  lock: string;
  restoreFile: string;
  seedFile: string;
  baselineBefore: string;
  baselineAfter: string;
  backupTmp: string;
  backup: string;
  manifest: string;
  displaced: string;
  /** A finished run's `pending/`, renamed to `done/<runId>/`; never pruned by the harness. */
  done: string;
  runs: string;
  /** The Herdr session touches it to stop a run at the next step (R3 S2-6). */
  stop: string;
};

/** `applications` is where scripts/install.sh and the .dmg put koko; the self-tests pass one in their temp home. */
export function pathsOf(home: string, applications = "/Applications"): Paths {
  const kokoFolder = join(home, "Library", "Application Support", kokoBundleId);
  const kokoApp = join(applications, "koko.spaces.app");
  const e2eRoot = join(home, "Library", "Application Support", "koko-spaces-e2e");
  const pending = join(e2eRoot, "pending");
  const backup = join(pending, "backup");
  return {
    home,
    kokoFolder,
    kokoSocket: join(kokoFolder, "socket", "koko.sock"),
    kokoApp,
    kokoBinary: join(kokoApp, "Contents", "MacOS", "KokoSpaces"),
    kokoCli: join(home, ".local", "bin", "koko"),
    e2eRoot,
    pending,
    lock: join(pending, "lock"),
    restoreFile: join(pending, "restore.json"),
    seedFile: join(pending, "seed.json"),
    baselineBefore: join(pending, "baseline-before-quit.json"),
    baselineAfter: join(pending, "baseline-after-quit.json"),
    backupTmp: join(pending, "backup.tmp"),
    backup,
    manifest: join(backup, "manifest.json"),
    displaced: join(pending, "displaced"),
    done: join(e2eRoot, "done"),
    runs: join(e2eRoot, "runs"),
    stop: join(e2eRoot, "STOP"),
  };
}
