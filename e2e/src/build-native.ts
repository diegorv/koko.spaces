// `bun run e2e:build`: builds the suite's Swift helpers with swiftc, outside Package.swift and
// scripts/lint.sh (D1 §1). A stamp next to each binary skips swiftc when no source changed.
import { createHash } from "node:crypto";
import { existsSync, mkdirSync, readdirSync, readFileSync, writeFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { makeProc, type Proc } from "./core/proc";

const e2eRoot = resolve(import.meta.dir, "..");
// An optimized build of every source; generous, because a cold toolchain is slow.
const swiftcTimeoutMs = 300_000;

const sourcesOf = (root: string, name: string): string[] =>
  readdirSync(join(root, "native", name))
    .filter((f) => f.endsWith(".swift"))
    .sort();

/** The sha256 of `native/<name>/*.swift` sorted by file name, each prefixed by its name. */
export function stampOf(name: string, root = e2eRoot): string {
  const hash = createHash("sha256");
  for (const file of sourcesOf(root, name)) hash.update(file).update(readFileSync(join(root, "native", name, file)));
  return hash.digest("hex");
}

/** The stamp of the last build of `name`, for the report header (D1 §6), or null before one. */
export function nativeStamp(name: string, root = e2eRoot): string | null {
  const file = join(root, ".build", `${name}.sha`);
  return existsSync(file) ? readFileSync(file, "utf8").trim() : null;
}

/** Builds `.build/<name>` unless the binary exists and its stamp matches the sources. */
export async function buildNative(name: string, o: { proc: Proc; root?: string; out?: (line: string) => void }): Promise<"built" | "up to date"> {
  const root = o.root ?? e2eRoot;
  const out = o.out ?? (() => {});
  const bin = join(root, ".build", name);
  const want = stampOf(name, root);
  if (existsSync(bin) && nativeStamp(name, root) === want) {
    out(`${name} up to date`);
    return "up to date";
  }
  mkdirSync(join(root, ".build"), { recursive: true });
  const sources = sourcesOf(root, name).map((f) => join(root, "native", name, f));
  const r = await o.proc.run(["swiftc", "-O", "-o", bin, ...sources], { timeoutMs: swiftcTimeoutMs });
  if (r.exit !== 0) {
    throw new Error(`swiftc failed building ${name} (exit ${r.exit}${r.timedOut ? ", timed out" : ""}):\n${r.stderr}`);
  }
  writeFileSync(`${bin}.sha`, `${want}\n`);
  out(`${name} built`);
  return "built";
}

/** Every native helper the live suite needs, built when stale. `run.ts` calls it right after the E2E_LIVE gate. */
export async function ensureNative(o: { proc?: Proc; out?: (line: string) => void } = {}): Promise<void> {
  const proc = o.proc ?? makeProc({ guardContext: () => ({ backupHeld: false }) });
  await buildNative("kh", { proc, out: o.out });
}

if (import.meta.main) await ensureNative({ out: (l) => console.log(l) });
