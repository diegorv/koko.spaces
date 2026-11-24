// The sources the static self-tests read: every .ts file under e2e/src and e2e/scenarios.
import { readFileSync } from "node:fs";
import { join, resolve } from "node:path";

export const e2eRoot = resolve(import.meta.dir, "../..");

/** Paths relative to e2e/, with their text. */
export function sources(): { path: string; text: string }[] {
  const glob = new Bun.Glob("{src,scenarios}/**/*.ts");
  return [...glob.scanSync({ cwd: e2eRoot })].sort().map((path) => ({ path, text: readFileSync(join(e2eRoot, path), "utf8") }));
}

/** The files, other than `allowed`, whose text holds any of `needles`, each with the needles it holds. */
export function offenders(needles: string[], allowed: string[], self: string): string[] {
  return sources()
    .filter((f) => f.path !== self && !allowed.includes(f.path))
    .flatMap((f) => {
      const hits = needles.filter((n) => f.text.includes(n));
      return hits.length === 0 ? [] : [`${f.path}: ${hits.join(", ")}`];
    });
}
