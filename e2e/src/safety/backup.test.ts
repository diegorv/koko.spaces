import { describe, expect, test } from "bun:test";
import { createHash } from "node:crypto";
import { existsSync, mkdirSync, readFileSync, symlinkSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { copyFile, moveAside } from "./fs";
import { backup, type Manifest } from "./backup";
import { defaultsExportFailures, FakeMac, ownerDefaults, ownerSettings, ownerSnapshot, ownerState } from "./fake-mac";
import type { RehomeRecord } from "./rehome";
import { sessionOn } from "./session-harness";

const sha = (s: string) => createHash("sha256").update(s).digest("hex");
const git = { sha: "abc1234", dirty: true };

async function backedUp(mac: FakeMac, o: Partial<Parameters<typeof backup>[0]> = {}): Promise<Manifest> {
  mkdirSync(mac.paths.pending, { recursive: true });
  return backup({ paths: mac.paths, proc: mac.proc(), runId: "run-1", git, kokoWasRunning: true, clock: mac.clock, ...o });
}

describe("backup", () => {
  test("the backup copies every file of koko's folder except socket, with sizes and sha256s, and exports koko's defaults domain", async () => {
    const mac = new FakeMac();
    symlinkSync("/etc/hosts", join(mac.paths.kokoFolder, "link"));
    const m = await backedUp(mac);
    expect(m.files).toEqual([
      { path: "old/state.json.bad", size: 4, sha256: sha("bad\n") },
      { path: "settings.json", size: ownerSettings.length, sha256: sha(ownerSettings) },
      { path: "snapshot.json", size: ownerSnapshot.length, sha256: sha(ownerSnapshot) },
      { path: "state.json", size: ownerState.length, sha256: sha(ownerState) },
    ]);
    expect(m.skipped).toEqual(["link"]);
    expect(m.absent).toEqual([]);
    const files = join(mac.paths.backup, "files");
    expect(readFileSync(join(files, "state.json"), "utf8")).toBe(ownerState);
    expect(readFileSync(join(files, "old", "state.json.bad"), "utf8")).toBe("bad\n");
    expect(existsSync(join(files, "socket"))).toBe(false);
    expect(m.defaults).toEqual({ sha256: sha(ownerDefaults) });
    expect(readFileSync(join(mac.paths.backup, "defaults.plist"), "utf8")).toBe(ownerDefaults);
    expect(mac.calls).toContainEqual(["defaults", "export", "dev.diegorv.koko-spaces", join(mac.paths.backupTmp, "defaults.plist")]);
  });

  test("an absent state.json, settings.json or snapshot.json is recorded as absent, independently of a successfully captured defaults domain", async () => {
    const mac = new FakeMac();
    const f = mac.paths.kokoFolder;
    moveAside(join(f, "state.json"), join(mac.home, "aside"));
    moveAside(join(f, "snapshot.json"), join(mac.home, "aside"));
    const m = await backedUp(mac);
    expect(m.absent).toEqual(["state.json", "snapshot.json"]);
    expect(m.defaults).toEqual({ sha256: sha(ownerDefaults) });
  });

  for (const fault of [...defaultsExportFailures, "absent"] as const) {
    test(`a ${fault} defaults capture is uncertain and never publishes a completed backup`, async () => {
      const mac = new FakeMac();
      if (fault === "absent") mac.kokoDefaults = null;
      else mac.defaultsExportFailure = fault;
      await expect(backedUp(mac)).rejects.toThrow("cannot safely capture defaults");
      expect(existsSync(mac.paths.backup)).toBe(false);
      expect(existsSync(join(mac.paths.backupTmp, "manifest.json"))).toBe(false);
      if (fault === "unreadable") expect(() => readFileSync(join(mac.paths.backupTmp, "defaults.plist"))).toThrow("EACCES");
      expect(mac.file("state.json")).toBe(ownerState);
      expect(mac.calls.filter((c) => c[0] === "defaults").map((c) => c[1])).toEqual(["export"]);
    });
  }

  test("the backup is renamed from backup.tmp to backup only after the manifest is written and every copy reads back with its sha256", async () => {
    const mac = new FakeMac();
    const corrupt = (src: string, dst: string) => {
      copyFile(src, dst);
      if (src.endsWith("settings.json")) writeFileSync(dst, "torn");
    };
    const e = await backedUp(mac, { copy: corrupt }).catch((x: unknown) => String(x));
    expect(e).toContain("settings.json");
    expect(existsSync(mac.paths.backup)).toBe(false);
    expect(existsSync(join(mac.paths.backupTmp, "manifest.json"))).toBe(true);
    // The owner's files are untouched.
    expect(mac.file("settings.json")).toBe(ownerSettings);
    expect(mac.file("state.json")).toBe(ownerState);

    const ok = new FakeMac();
    await backedUp(ok);
    expect(existsSync(ok.paths.backupTmp)).toBe(false);
    expect(JSON.parse(readFileSync(ok.paths.manifest, "utf8")).runId).toBe("run-1");
  });

  test("the manifest records the run id, git sha, koko's version, build and binary sha256, and whether koko was running", async () => {
    const mac = new FakeMac();
    const m = await backedUp(mac, { kokoWasRunning: false, extra: [{ name: "rehome.json", data: '{"w":1}' }] });
    const written = JSON.parse(readFileSync(mac.paths.manifest, "utf8")) as Manifest;
    expect(written).toEqual(m);
    expect(m).toMatchObject({
      schema: 1,
      runId: "run-1",
      createdAt: new Date(mac.clock.now()).toISOString(),
      git,
      koko: { version: "0.4.0", build: "57", binarySha256: sha("binary 57"), appPath: mac.paths.kokoApp },
      kokoWasRunning: false,
      extra: [{ name: "rehome.json", sha256: sha('{"w":1}') }],
    });
    expect(readFileSync(join(mac.paths.backup, "rehome.json"), "utf8")).toBe('{"w":1}');
    const plist = join(mac.paths.kokoApp, "Contents", "Info.plist");
    expect(mac.calls).toContainEqual(["plutil", "-extract", "CFBundleShortVersionString", "raw", "-o", "-", plist]);
    expect(mac.calls).toContainEqual(["plutil", "-extract", "CFBundleVersion", "raw", "-o", "-", plist]);
  });

  test("rehome.json is read before koko is quit and written into pending/backup.tmp before the rename to pending/backup", async () => {
    const mac = new FakeMac();
    const record: RehomeRecord = { schema: 1, takenAt: "t", revision: "68444:13", displays: [], windows: [] };
    const order: string[] = [];
    let inTmpBeforeRename = false;
    mac.onArgv = (argv) => {
      if (argv[2] === 'tell application id "dev.diegorv.koko-spaces" to quit' && order.length === 1) order.push("quit");
      // The backup reads koko's build after writing its extras and before the rename.
      if (argv[0] === "plutil" && existsSync(join(mac.paths.backupTmp, "rehome.json")) && !existsSync(mac.paths.backup)) inTmpBeforeRename = true;
    };
    let atBackup: { manifest: Manifest; rehome: string } | null = null;
    const s = sessionOn(mac, {
      recordDesk: async () => {
        order.push(`record, koko running ${mac.koko.running}`);
        return record;
      },
      boundary: async (b) => {
        if (b === "backup") atBackup = { manifest: JSON.parse(readFileSync(mac.paths.manifest, "utf8")) as Manifest, rehome: readFileSync(join(mac.paths.backup, "rehome.json"), "utf8") };
      },
    });
    await s.session.run();
    expect(order).toEqual(["record, koko running true", "quit"]);
    expect(inTmpBeforeRename).toBe(true);
    expect(atBackup).not.toBeNull();
    const at = atBackup as unknown as { manifest: Manifest; rehome: string };
    expect(JSON.parse(at.rehome)).toEqual(record);
    expect(at.manifest.extra).toEqual([{ name: "rehome.json", sha256: sha(at.rehome) }]);
  });
});
