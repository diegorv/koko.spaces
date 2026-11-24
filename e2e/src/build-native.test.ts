import { describe, expect, test } from "bun:test";
import { createHash } from "node:crypto";
import { existsSync, mkdirSync, mkdtempSync, readFileSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { buildNative, nativeStamp, stampOf } from "./build-native";
import type { Proc, RunResult } from "./core/proc";

/** A temp e2e root with `native/kh/` sources, and a swiftc that only writes its `-o` file. */
function setup(exit = 0) {
  const root = mkdtempSync(join(tmpdir(), "kh-build-"));
  mkdirSync(join(root, "native", "kh"), { recursive: true });
  // Written out of name order, so the stamp's order cannot come from the file system's.
  writeFileSync(join(root, "native", "kh", "main.swift"), "print(1)\n");
  writeFileSync(join(root, "native", "kh", "Keys.swift"), "let k = 2\n");
  writeFileSync(join(root, "native", "kh", "notes.txt"), "not a source\n");
  const calls: string[][] = [];
  const proc: Proc = {
    spawned: 0,
    async run(argv) {
      calls.push(argv);
      const out = argv[argv.indexOf("-o") + 1] as string;
      if (exit === 0) writeFileSync(out, "binary");
      const r: RunResult = { argv, exit, signal: null, stdout: "", stderr: exit === 0 ? "" : "error: nope", ms: 1, timedOut: false };
      return r;
    },
    start() {
      throw new Error("the build starts no long-lived child");
    },
  };
  const lines: string[] = [];
  const build = () => buildNative("kh", { proc, root, out: (l) => void lines.push(l) });
  return { root, calls, lines, build };
}

describe("build-native", () => {
  test("the kh stamp is the sha256 of the sources sorted by name, and a changed source makes the build stale", async () => {
    const h = setup();
    const want = createHash("sha256").update("Keys.swift").update("let k = 2\n").update("main.swift").update("print(1)\n").digest("hex");
    expect(stampOf("kh", h.root)).toBe(want);
    expect(nativeStamp("kh", h.root)).toBeNull();

    expect(await h.build()).toBe("built");
    expect(h.calls).toEqual([
      ["swiftc", "-O", "-o", join(h.root, ".build", "kh"), join(h.root, "native", "kh", "Keys.swift"), join(h.root, "native", "kh", "main.swift")],
    ]);
    expect(readFileSync(join(h.root, ".build", "kh.sha"), "utf8").trim()).toBe(want);
    expect(nativeStamp("kh", h.root)).toBe(want);

    writeFileSync(join(h.root, "native", "kh", "Keys.swift"), "let k = 3\n");
    expect(stampOf("kh", h.root)).not.toBe(want);
    expect(await h.build()).toBe("built");
    expect(h.calls).toHaveLength(2);
    expect(nativeStamp("kh", h.root)).toBe(stampOf("kh", h.root));
  });

  test("an up-to-date build runs no swiftc", async () => {
    const h = setup();
    await h.build();
    expect(await h.build()).toBe("up to date");
    expect(h.calls).toHaveLength(1);
    expect(h.lines).toEqual(["kh built", "kh up to date"]);
  });

  test("a missing binary is rebuilt even when the stamp matches, and a failed swiftc writes no stamp", async () => {
    const h = setup();
    mkdirSync(join(h.root, ".build"));
    writeFileSync(join(h.root, ".build", "kh.sha"), stampOf("kh", h.root));
    expect(await h.build()).toBe("built");
    expect(h.calls).toHaveLength(1);

    const failing = setup(1);
    expect(failing.build()).rejects.toThrow("swiftc failed building kh (exit 1)");
    await failing.build().catch(() => undefined);
    expect(existsSync(join(failing.root, ".build", "kh.sha"))).toBe(false);
  });
});

describe("build-native, the KokoE2EWindow app", () => {
  test("the KokoE2EWindow build writes an app bundle with its plist and a stamp, and an unchanged source skips swiftc", async () => {
    const root = mkdtempSync(join(tmpdir(), "window-build-"));
    const native = join(root, "native", "KokoE2EWindow");
    mkdirSync(native, { recursive: true });
    writeFileSync(join(native, "main.swift"), "print(1)\n");
    writeFileSync(join(native, "Info.plist"), "<plist>window</plist>\n");
    const calls: string[][] = [];
    const proc: Proc = {
      spawned: 0,
      async run(argv) {
        calls.push(argv);
        if (argv[0] === "swiftc") writeFileSync(argv[argv.indexOf("-o") + 1] as string, "binary");
        const r: RunResult = { argv, exit: 0, signal: null, stdout: "", stderr: "", ms: 1, timedOut: false };
        return r;
      },
      start() {
        throw new Error("the build starts no long-lived child");
      },
    };
    const app = join(root, ".build", "KokoE2EWindow.app");
    const bin = join(app, "Contents", "MacOS", "KokoE2EWindow");
    const build = () => buildNative("KokoE2EWindow", { proc, root });

    expect(await build()).toBe("built");
    expect(calls).toEqual([
      ["swiftc", "-O", "-o", bin, join(native, "main.swift")],
      ["codesign", "--force", "--sign", "-", app],
    ]);
    expect(readFileSync(join(app, "Contents", "Info.plist"), "utf8")).toBe("<plist>window</plist>\n");
    // The plist is part of the stamp: an app bundle is its sources and its plist.
    const want = createHash("sha256").update("Info.plist").update("<plist>window</plist>\n").update("main.swift").update("print(1)\n").digest("hex");
    expect(nativeStamp("KokoE2EWindow", root)).toBe(want);
    expect(readFileSync(join(root, ".build", "KokoE2EWindow.sha"), "utf8").trim()).toBe(want);

    expect(await build()).toBe("up to date");
    expect(calls).toHaveLength(2);
    writeFileSync(join(native, "Info.plist"), "<plist>changed</plist>\n");
    expect(await build()).toBe("built");
    expect(calls).toHaveLength(4);
  });
});
