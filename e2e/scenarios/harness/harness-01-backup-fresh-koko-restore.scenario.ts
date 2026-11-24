import { existsSync, readdirSync, readFileSync, statSync } from "node:fs";
import { join } from "node:path";
import { fail, fresh, pass, scenario, type T } from "../../src/dsl/scenario";
import { sha256OfFile, type Manifest } from "../../src/safety/backup";
import type { SafetyPort } from "../../src/safety/session";

type Ctx = { ping?: string; state?: string; settings?: string | null };

const port = (t: T): SafetyPort => {
  if (t.ports.safety === undefined) throw new Error("no safety port: harness-01 runs only in a live session");
  return t.ports.safety;
};

const parsed = (text: string | null | undefined): Record<string, unknown> | null => {
  try {
    const v: unknown = JSON.parse(text ?? "");
    return typeof v === "object" && v !== null ? (v as Record<string, unknown>) : null;
  } catch {
    return null;
  }
};

/** Every file under `dir`, by path relative to it. */
const filesUnder = (dir: string): string[] =>
  readdirSync(dir, { recursive: true })
    .map(String)
    .filter((p) => statSync(join(dir, p)).isFile())
    .sort();

export default scenario<Ctx>({
  id: "harness-01",
  title: "The owner's koko state is backed up, koko starts fresh, and the state comes back",
  story: "Before the suite changes anything on the desk, the owner's workspaces, templates and settings must be safe, and come back byte for byte.",
  catches: "A backup that misses a file, a fresh start that keeps old workspaces or loses the bar inset, a restore that overwrites or deletes.",
  tags: ["harness"],
  start: fresh(),
  mayMove: [],
  context: () => ({}),
  steps: [
    {
      text: "Check the backup koko's files went into",
      driver: "none",
      why: "before the desk changes, the owner's state must be safe on disk, byte for byte",
      async run() {},
      checks: [
        {
          name: "harness01.c1 backup-matches-manifest",
          expect: "every backed-up file has the size and sha256 the manifest recorded, and the defaults domain is recorded",
          async judge(t) {
            const { paths } = port(t);
            const seenBy = `${paths.manifest} and the files beside it`;
            if (!existsSync(paths.manifest)) return fail({ expected: "a manifest", actual: "no manifest in pending/backup", seenBy });
            const m = JSON.parse(readFileSync(paths.manifest, "utf8")) as Manifest;
            const dir = join(paths.backup, "files");
            const problems = m.files.flatMap((f) => {
              const p = join(dir, f.path);
              if (!existsSync(p)) return [`${f.path} is missing`];
              if (statSync(p).size !== f.size) return [`${f.path} has ${statSync(p).size} bytes, the manifest ${f.size}`];
              return sha256OfFile(p) === f.sha256 ? [] : [`${f.path} has another sha256`];
            });
            const listed = new Set(m.files.map((f) => f.path));
            problems.push(...filesUnder(dir).filter((p) => !listed.has(p)).map((p) => `${p} is not in the manifest`));
            if ("sha256" in m.defaults) {
              const plist = join(paths.backup, "defaults.plist");
              if (!existsSync(plist) || sha256OfFile(plist) !== m.defaults.sha256) problems.push("defaults.plist does not match its sha256");
            } else if (m.defaults.absent !== true) problems.push("the defaults domain is not recorded");
            const v = {
              expected: `${m.files.length} files as the manifest says, and the defaults domain recorded`,
              actual: problems.length === 0 ? `${m.files.length} files match; defaults ${"sha256" in m.defaults ? "exported" : "absent"}` : problems.join("; "),
              seenBy,
            };
            return problems.length === 0 ? pass(v) : fail(v);
          },
        },
      ],
    },
    {
      text: "Ask the fresh koko whether it is ready and what it sees",
      driver: "cli",
      why: "every desk scenario starts from a koko that knows nothing and is trusted",
      async run(t, ctx) {
        const p = port(t);
        ctx.ping = await p.ping();
        ctx.state = await p.state();
        const live = join(p.paths.kokoFolder, "settings.json");
        ctx.settings = existsSync(live) ? readFileSync(live, "utf8") : null;
      },
      checks: [
        {
          name: "harness01.c2 koko-ready-and-trusted",
          expect: "koko ping says ready and trusted",
          async judge(_t, ctx) {
            const ping = parsed(ctx.ping);
            const v = { expected: "ready true, trust trusted", actual: ping === null ? `no JSON: ${ctx.ping}` : `ready ${String(ping.ready)}, trust ${String(ping.trust)}`, seenBy: "koko ping" };
            return ping?.ready === true && ping.trust === "trusted" ? pass(v) : fail(v);
          },
        },
        {
          name: "harness01.c3 seeded-settings",
          expect: "koko's live settings have the seeded bar inset and border colour, and the e2e templates with their accordions",
          async judge(t, ctx) {
            const p = port(t);
            const seed = p.seed();
            const live = parsed(ctx.settings);
            const seenBy = `${join(p.paths.kokoFolder, "settings.json")}, values compared`;
            if (seed === null || live === null) return fail({ expected: "a seed and a live settings.json", actual: seed === null ? "no seed" : "no readable settings.json", seenBy });
            const problems: string[] = [];
            if (live.barTopInset !== seed.barTopInset) problems.push(`barTopInset ${String(live.barTopInset)}, seeded ${seed.barTopInset}`);
            // koko writes the colour as uppercase hex and every object with sorted keys, so neither case nor key order counts.
            if (String(live.focusBorderColor ?? "").toUpperCase() !== (seed.focusBorderColor ?? "").toUpperCase()) problems.push(`focusBorderColor ${String(live.focusBorderColor ?? "none")}, seeded ${seed.focusBorderColor ?? "none"}`);
            const templates = Array.isArray(live.templates) ? (live.templates as { name?: unknown; zones?: unknown; accordions?: unknown }[]) : [];
            for (const want of p.seedTemplates) {
              const got = templates.find((x) => x.name === want.name);
              if (got === undefined) problems.push(`no template "${want.name}"`);
              else if (!Bun.deepEquals(got.zones, want.zones) || !Bun.deepEquals(got.accordions ?? [], want.accordions)) {
                problems.push(`template "${want.name}" has other zones or accordions`);
              }
            }
            const v = {
              expected: `barTopInset ${seed.barTopInset}, border ${seed.focusBorderColor ?? "none"}, ${p.seedTemplates.map((x) => x.name).join(", ")}`,
              actual: problems.length === 0 ? "as seeded" : problems.join("; "),
              seenBy,
            };
            return problems.length === 0 ? pass(v) : fail(v);
          },
        },
        {
          name: "harness01.c4 fresh-desk",
          expect: "koko state is live, with one workspace per display and no window in a zone",
          async judge(_t, ctx) {
            const s = parsed(ctx.state);
            const displays = Array.isArray(s?.displays) ? (s.displays as { activeWorkspace?: unknown }[]) : [];
            const workspaces = Array.isArray(s?.workspaces) ? (s.workspaces as { windows?: { placement?: unknown }[] }[]) : [];
            const zoned = workspaces.flatMap((w) => w.windows ?? []).filter((w) => w.placement === "zone").length;
            const shown = new Set(displays.map((d) => d.activeWorkspace).filter((x) => x !== null && x !== undefined));
            const v = {
              expected: "source live, as many workspaces as displays, each display showing its own, 0 windows in a zone",
              actual: `source ${String(s?.source)}, ${displays.length} displays, ${workspaces.length} workspaces, ${shown.size} shown, ${zoned} windows in a zone`,
              seenBy: "koko state",
            };
            const ok = s?.source === "live" && displays.length > 0 && workspaces.length === displays.length && shown.size === displays.length && zoned === 0;
            return ok ? pass(v) : fail(v);
          },
        },
      ],
    },
  ],
  never: [{ name: "no-input-no-delete", text: "no key, click or drag is posted, no app is launched or quit, and none of the owner's files is deleted" }],
  leaves: "koko on a fresh state with the seeded settings; the teardown puts the owner's files back and relaunches koko as it was",
});
