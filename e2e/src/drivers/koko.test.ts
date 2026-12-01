import { describe, expect, test } from "bun:test";
import { mkdirSync, mkdtempSync, realpathSync, symlinkSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { FakeClock } from "../core/clock";
import type { Proc, RunResult } from "../core/proc";
import { runScenarios } from "../dsl/runner";
import { nothing, scenario } from "../dsl/scenario";
import { actedLine, endedLine, engineErrorLine, errorLine, exitTable, mutationLine, pingLine } from "../fixtures/koko-replies";
import { fileArrangementA, liveArrangementA } from "../fixtures/koko-state";
import { ContractDrift } from "../oracles/state";
import { FakeMac } from "../safety/fake-mac";
import { pathsOf } from "../safety/paths";
import { createKoko, EXIT_OF, HarnessBug, KokoAbort, KokoDown, kokoPreflight, type ErrorCode, type Koko } from "./koko";

type Answer = { exit: number | null; stdout?: string; stderr?: string; timedOut?: boolean };

/** A koko CLI whose every answer comes from `answer(args)`, the argv after the binary. */
function setup(answer: (args: string[], n: number) => Answer) {
  const mac = new FakeMac();
  const clock = new FakeClock();
  const calls: { argv: string[]; timeoutMs: number }[] = [];
  const proc: Proc = {
    spawned: 0,
    async run(argv, o) {
      calls.push({ argv, timeoutMs: o.timeoutMs });
      const a = answer(argv.slice(1), calls.length);
      const r: RunResult = { argv, exit: a.exit, signal: null, stdout: a.stdout ?? "", stderr: a.stderr ?? "", ms: 1, timedOut: a.timedOut ?? false };
      return r;
    },
    start() {
      throw new Error("the koko driver starts no long-lived child");
    },
  };
  const koko = createKoko({ proc, clock, paths: mac.paths });
  const binary = realpathSync(join(mac.paths.kokoApp, "Contents", "MacOS", "koko"));
  return { mac, clock, calls, koko, binary, args: () => calls.map((c) => c.argv.slice(1)) };
}

const ok: Answer = { exit: 0, stdout: `${mutationLine.text}\n` };

/** The Engine's error reply with `code` and its exit. */
function failure(code: string, exit: number, o: { revision?: string; message?: string } = {}): Answer {
  const r = JSON.parse(engineErrorLine.text) as { error: { code: string; message: string }; revision?: string };
  r.error.code = code;
  if (o.message !== undefined) r.error.message = o.message;
  if (o.revision !== undefined) r.revision = o.revision;
  return { exit, stdout: `${JSON.stringify(r)}\n`, stderr: `koko: ${r.error.message}\n` };
}

const pingOf = (o: { revision?: string; ready?: boolean; trust?: string } = {}): Answer => {
  const p = JSON.parse(pingLine.text) as Record<string, unknown>;
  return { exit: 0, stdout: `${JSON.stringify({ ...p, ...o })}\n` };
};

async function thrown(p: Promise<unknown>): Promise<Error> {
  try {
    await p;
  } catch (e) {
    return e as Error;
  }
  throw new Error("did not throw");
}

const help = [
  "koko send <workspace> --window <key|front> [--dry-run] [--if-rev <revision>] [--json]",
  "koko zone <n> --window <key|front> [--dry-run] [--if-rev <revision>] [--json]",
].join("\n");
const oldHelp = ["koko send <workspace> [--dry-run] [--json]", "koko zone <n> [--dry-run] [--json]"].join("\n");

describe("drivers/koko", () => {
  test("every mutation runs with --json and returns the parsed reply", async () => {
    const h = setup(() => ok);
    const m = "main";
    const aw = "D4E2A7C9-3B5F-4A1E-8C6D-0F9B7E5A3C21#0" as const;
    const k: Koko = h.koko;
    const runs: [Promise<unknown>, string[]][] = [
      [k.switchTo(2, m), ["switch", "2", "--display", "main"]],
      [k.switchTo("id:9", aw, { ifRev: "68444:13", dryRun: true }), ["switch", "--if-rev", "68444:13", "--dry-run", "id:9", "--display", aw]],
      [k.newWorkspace("Mail", m), ["new", "--name", "Mail", "--display", "main"]],
      [k.template("Halves", 2), ["template", "Halves", "--workspace", "2"]],
      [k.variant(2, "id:9"), ["variant", "2", "--workspace", "id:9"]],
      [k.save("Mine", "Dev", { overwrite: true }), ["save", "Mine", "--overwrite", "--workspace", "Dev"]],
      [k.zone(2, 7), ["zone", "2", "--window", "7"]],
      [k.zone(1, 7, { seat: true }), ["zone", "1", "--window", "7", "--seat"]],
      [k.send("Dev", 7), ["send", "Dev", "--window", "7"]],
      [k.focus(7), ["focus", "7"]],
      [k.focusDisplay(aw), ["focus-display", aw]],
      [k.rename(1, "Code"), ["rename", "1", "Code"]],
      [k.showAll(), ["show-all"]],
      [k.showAll({ off: true }), ["show-all", "--off"]],
      [k.deleteWorkspace(3, "Mail", m), ["delete", "3", "--yes", "--into", "Mail", "--display", "main"]],
      [k.variantAdd("Wide", 1), ["variant-add", "Wide", "--workspace", "1"]],
      [k.variantRename(2, "Narrow", 1), ["variant-rename", "2", "Narrow", "--workspace", "1"]],
      [k.variantDelete("Narrow", 1), ["variant-delete", "Narrow", "--yes", "--workspace", "1"]],
      [k.seat("com.google.Chrome", 2, 3, { variant: "Wide" }), ["seat", "com.google.Chrome", "2", "--variant", "Wide", "--workspace", "3"]],
      [k.unseat("com.google.Chrome", "id:9"), ["unseat", "com.google.Chrome", "--workspace", "id:9"]],
      [k.ruleSet("com.tinyspeck.slackmacgap", 3), ["rule-set", "com.tinyspeck.slackmacgap", "3"]],
      [k.ruleRemove("com.tinyspeck.slackmacgap"), ["rule-remove", "com.tinyspeck.slackmacgap"]],
      [k.prefer(4, "externo 01"), ["prefer", "4", "externo 01"]],
      [k.prefer(4, null), ["prefer", "4", "--clear"]],
      [k.moveWorkspace(2, aw), ["move-workspace", "2", "--display", aw]],
      [k.swap(3, m), ["swap", "3", "--display", "main"]],
      [k.renumber("id:9", 2), ["renumber", "id:9", "2"]],
    ];
    const results = await Promise.all(runs.map(([p]) => p));
    // --json right after the command name, so the flags stay ahead of any `--`.
    expect(h.args()).toEqual(runs.map(([, a]) => [a[0] as string, "--json", ...a.slice(1)]));
    expect(h.calls.every((c) => c.argv[0] === h.binary && c.timeoutMs === 7_000)).toBe(true);
    const r = await k.switchTo(2, m);
    expect(r.exit).toBe(0);
    expect(r.reply).toEqual(JSON.parse(mutationLine.text) as typeof r.reply);
    expect(r.notes).toEqual([]);
    expect(results).toHaveLength(runs.length);
  });

  test("a reply's acted is read with its workspace, window and variant, and a malformed one is contract drift", async () => {
    const r = await setup(() => ({ exit: 0, stdout: `${actedLine.text}\n` })).koko.send("id:10", 57);
    expect(r.reply.acted).toEqual({
      variant: { name: "Wide", number: 2 },
      window: { app: "com.apple.Terminal", key: 57 },
      workspace: { id: 10, name: "Spare", number: null },
    });
    const drifted = actedLine.text.replace('"key":57', '"key":"57"');
    const e = await thrown(setup(() => ({ exit: 0, stdout: `${drifted}\n` })).koko.send("id:10", 57));
    expect(e).toBeInstanceOf(ContractDrift);
  });

  test("a reply's ended is read as the modes it names, in order, and an unknown one is contract drift", async () => {
    const r = await setup(() => ({ exit: 0, stdout: `${endedLine.text}\n` })).koko.switchTo(1, "main");
    expect(r.reply.ended).toEqual(["showAll", "buildMode", "namePrompt"]);
    const drifted = endedLine.text.replace('"namePrompt"', '"renamePrompt"');
    const e = await thrown(setup(() => ({ exit: 0, stdout: `${drifted}\n` })).koko.switchTo(1, "main"));
    expect(e).toBeInstanceOf(ContractDrift);
  });

  test("the CLI must be the installed app's binary", async () => {
    const home = mkdtempSync(join(tmpdir(), "koko-cli-"));
    const paths = pathsOf(home, join(home, "Applications"));
    mkdirSync(dirname(paths.kokoCli), { recursive: true });
    writeFileSync(join(paths.home, "elsewhere-koko"), "");
    symlinkSync(join(paths.home, "elsewhere-koko"), paths.kokoCli);
    let spawned = 0;
    const proc: Proc = { spawned: 0, run: async () => (spawned++, {}) as RunResult, start: () => ({}) as never };
    const e = await thrown(createKoko({ proc, paths }).showAll());
    expect(e).toBeInstanceOf(HarnessBug);
    expect(e.message).toContain("not into");
    expect(spawned).toBe(0);
  });

  test("refused with exit 4 is returned to the scenario, while not_trusted, not_ready and shutting_down with exit 4 abort the run", async () => {
    const refused = await setup(() => failure("refused", 4, { message: "No zone 4" })).koko.zone(4, 7);
    expect(refused.reply.ok).toBe(false);
    expect(refused.exit).toBe(4);
    expect(refused.reply.error).toEqual({ code: "refused", message: "No zone 4", choices: ["1", "2", "3", "id:9"] });
    for (const code of ["not_trusted", "not_ready", "shutting_down"]) {
      const e = await thrown(setup(() => failure(code, 4)).koko.zone(4, 7));
      expect(e).toBeInstanceOf(KokoAbort);
      expect((e as KokoAbort).code).toBe(code as KokoAbort["code"]);
    }
    // The first abort is kept for the run's shouldStop; a later one does not replace it.
    let code = "refused";
    const h = setup(() => failure(code, 4, { message: code }));
    await h.koko.zone(4, 7);
    expect(h.koko.aborted()).toBeNull();
    code = "not_trusted";
    await thrown(h.koko.zone(4, 7));
    code = "shutting_down";
    await thrown(h.koko.zone(4, 7));
    expect(h.koko.aborted()).toBe("koko cannot go on (not_trusted): not_trusted");
  });

  test("no_such_* and ambiguous replies are returned with ok false and their choices", async () => {
    const codes: ErrorCode[] = ["no_such_workspace", "no_such_display", "no_such_zone", "no_such_template", "no_such_variant", "no_such_window", "ambiguous"];
    for (const code of codes) {
      const r = await setup(() => failure(code, 3)).koko.switchTo("Mail", "main");
      expect([r.reply.ok, r.exit, r.reply.error?.code, r.reply.error?.choices]).toEqual([false, 3, code, ["1", "2", "3", "id:9"]]);
    }
  });

  test("the exit-69 codes throw KokoDown with the code", async () => {
    const client = (code: string) => ({ exit: 69, stdout: `{"error":{"choices":[],"code":"${code}","message":"koko is down"},"ok":false}\n` });
    for (const code of ["not_running", "not_responding", "path_too_long"]) {
      const e = await thrown(setup(() => client(code)).koko.showAll());
      expect(e).toBeInstanceOf(KokoDown);
      expect((e as KokoDown).code).toBe(code as KokoDown["code"]);
    }
    // A server's own protocol_mismatch reply is exit 69 too.
    const e = await thrown(setup(() => ({ exit: 69, stdout: errorLine.text })).koko.showAll());
    expect((e as KokoDown).code).toBe("protocol_mismatch");
    expect(e.message).toContain("koko stopped answering");
    // A read's exit 69 prints no JSON, so its code is unknown.
    const ping = await thrown(setup(() => ({ exit: 69, stderr: "koko: koko is not running\n" })).koko.ping());
    expect([ping instanceof KokoDown, (ping as KokoDown).code]).toEqual([true, null]);
    expect(ping.message).toContain("koko is not running");
    // A read's exit 4 is the Engine's shutting_down, also printed with no JSON: koko is quitting.
    const quitting = await thrown(setup(() => ({ exit: 4, stderr: "koko: koko is shutting down\n" })).koko.state());
    expect([quitting instanceof KokoDown, (quitting as KokoDown).code]).toEqual([true, "shutting_down"]);
    expect(quitting.message).toContain("koko is shutting down");
    // A CLI that outlives its own 5 s deadline is down too.
    expect(await thrown(setup(() => ({ exit: null, timedOut: true })).koko.showAll())).toBeInstanceOf(KokoDown);
  });

  test("a usage error throws a harness bug", async () => {
    const e = await thrown(setup(() => ({ exit: 2, stdout: '{"error":{"choices":[],"code":"usage","message":"switch needs a workspace"},"ok":false}' })).koko.showAll());
    expect(e).toBeInstanceOf(HarnessBug);
    expect(e.message).toContain("switch needs a workspace");
  });

  test("an exit code outside its error code's group throws ContractDrift naming both", async () => {
    const e = await thrown(setup(() => failure("refused", 3)).koko.showAll());
    expect(e).toBeInstanceOf(ContractDrift);
    expect(e.message).toContain("exited 3");
    expect(e.message).toContain("refused exits 4");
    const success = await thrown(setup(() => ({ ...ok, exit: 1 })).koko.showAll());
    expect(success).toBeInstanceOf(ContractDrift);
    expect(success.message).toContain("a success exits 0");
    const unknown = await thrown(setup(() => failure("no_such_planet", 3)).koko.showAll());
    expect(unknown).toBeInstanceOf(ContractDrift);
    expect(unknown.message).toContain("error.code");
  });

  test("stdout that is not one JSON object throws a harness bug with stdout and stderr", async () => {
    for (const stdout of ["", "not json", `${mutationLine.text}\n${mutationLine.text}\n`, "[1]"]) {
      const e = await thrown(setup(() => ({ exit: 0, stdout, stderr: "koko: warning: another build" })).koko.showAll());
      expect(e).toBeInstanceOf(HarnessBug);
      expect(e.message).toContain(`stdout: ${JSON.stringify(stdout)}`);
      expect(e.message).toContain("koko: warning: another build");
    }
  });

  test("a display-scoped command without --display, or with focused or a reading-order number, is a harness bug", async () => {
    const h = setup(() => ok);
    for (const cmd of ["switch", "delete", "new", "move-workspace", "swap"]) {
      expect(await thrown(h.koko.mutate([cmd, "2"]))).toBeInstanceOf(HarnessBug);
      for (const bad of ["focused", "1", "2"]) expect(await thrown(h.koko.mutate([cmd, "2", "--display", bad]))).toBeInstanceOf(HarnessBug);
    }
    expect(h.calls).toEqual([]);
    await h.koko.mutate(["switch", "2", "--display", "main"]);
    await h.koko.mutate(["switch", "2", "--display", "37D8832A-2D66-02CA-B9F7-8F30A301B230#0"]);
    expect(h.calls).toHaveLength(2);
  });

  test("a workspace-scoped command without --workspace, or with --display, is a harness bug", async () => {
    const h = setup(() => ok);
    for (const cmd of ["template", "variant", "save", "variant-add", "variant-rename", "variant-delete", "seat", "unseat"]) {
      expect(await thrown(h.koko.mutate([cmd, "2"]))).toBeInstanceOf(HarnessBug);
      expect(await thrown(h.koko.mutate([cmd, "2", "--display", "main"]))).toBeInstanceOf(HarnessBug);
      expect(await thrown(h.koko.mutate([cmd, "2", "--workspace", "1", "--display", "main"]))).toBeInstanceOf(HarnessBug);
    }
    expect(h.calls).toEqual([]);
    await h.koko.mutate(["template", "Halves", "--workspace", "id:9"]);
    await h.koko.mutate(["save", "--workspace", "2", "--", "--display"]);
    expect(h.calls).toHaveLength(2);
  });

  test("a revision conflict is retried once with the reply's revision and noted, and a second conflict is returned", async () => {
    const once = setup((_a, n) => (n === 1 ? failure("revision_conflict", 5, { revision: "68444:14" }) : ok));
    const r = await once.koko.switchTo(2, "main", { ifRev: "68444:13" });
    expect(r.reply.ok).toBe(true);
    expect(once.args().map((a) => a.slice(0, 4))).toEqual([
      ["switch", "--json", "--if-rev", "68444:13"],
      ["switch", "--json", "--if-rev", "68444:14"],
    ]);
    expect(r.notes).toEqual(["the revision moved from 68444:13 to 68444:14 between reading and acting; retried once"]);

    const twice = setup((_a, n) => failure("revision_conflict", 5, { revision: `68444:${13 + n}` }));
    const second = await twice.koko.switchTo(2, "main", { ifRev: "68444:13" });
    expect(twice.calls).toHaveLength(2);
    expect([second.reply.ok, second.reply.error?.code, second.exit]).toEqual([false, "revision_conflict", 5]);

    // Without --if-rev there is nothing to retry.
    const plain = setup(() => failure("revision_conflict", 5, { revision: "68444:14" }));
    expect((await plain.koko.switchTo(2, "main")).reply.error?.code).toBe("revision_conflict");
    expect(plain.calls).toHaveLength(1);
  });

  test("waitRevision polls ping until the revision moves, or reports the cap", async () => {
    const h = setup((_a, n) => pingOf({ revision: n < 4 ? "68444:13" : "68444:14" }));
    const moved = await h.koko.waitRevision("68444:13");
    expect(moved.ok && moved.value.revision).toBe("68444:14");
    expect(moved.ms).toBe(300);
    expect(h.args().every((a) => a.join(" ") === "ping")).toBe(true);

    const still = setup(() => pingOf());
    const capped = await still.koko.waitRevision("68444:13", 500);
    expect(capped.ok).toBe(false);
    expect(capped.ms).toBe(500);
    expect(!capped.ok && capped.what).toContain("68444:13");
  });

  test("waitReady polls ping until ready and trusted", async () => {
    const answers: Answer[] = [{ exit: 4, stderr: "koko: koko is shutting down\n" }, { exit: 69, stderr: "koko: koko is not running\n" }, pingOf({ ready: false }), pingOf({ trust: "untrusted" }), pingOf()];
    const h = setup((_a, n) => answers[Math.min(n, answers.length) - 1] as Answer);
    const ready = await h.koko.waitReady();
    expect(ready.ok).toBe(true);
    expect(ready.ms).toBe(800);
    const never = await setup(() => pingOf({ trust: "revoked" })).koko.waitReady(1_000);
    expect([never.ok, never.ms]).toEqual([false, 1_000]);
  });

  test("state refuses a read model from the file", async () => {
    const live = setup(() => ({ exit: 0, stdout: liveArrangementA.text }));
    expect((await live.koko.state()).revision).toBe("68444:13");
    expect(live.args()).toEqual([["state"]]);
    const e = await thrown(setup(() => ({ exit: 0, stdout: fileArrangementA.text, stderr: "koko: koko is not running, so this is the desk from …\n" })).koko.state());
    expect(e).toBeInstanceOf(KokoDown);
    expect(e.message).toContain("koko state fell back to state.json");
    // waitState reads the live state until the predicate holds.
    const focused = setup(() => ({ exit: 0, stdout: liveArrangementA.text }));
    const s = await focused.koko.waitState((st) => st.focusedDisplay?.startsWith("D4E2") ?? false, "the AW to have focus");
    expect(s.ok).toBe(true);
  });

  test("the capability probe marks a command present on exit 0 and missing on exit 2, and send and zone need --window in their help", async () => {
    const h = setup(([cmd]) => (cmd === "seat" || cmd === "unseat" ? { exit: 2, stderr: "koko: unknown arguments" } : { exit: 0, stdout: cmd === "zone" ? oldHelp : help }));
    await h.koko.probe();
    expect(h.args().every((a) => a.length === 2 && a[1] === "--help")).toBe(true);
    expect(h.args().map((a) => a[0])).toContain("move-workspace");
    expect([h.koko.has("switch"), h.koko.has("send"), h.koko.has("seat"), h.koko.has("unseat"), h.koko.has("zone")]).toEqual([true, true, false, false, false]);
    const odd = setup(() => ({ exit: 1 }));
    expect(await thrown(odd.koko.probe())).toBeInstanceOf(HarnessBug);
  });

  test("a missing hard requirement refuses with the cli-evolution Issue that adds it, and a missing soft one skips the scenarios that need it", async () => {
    const answer = (missing: string[]) => (args: string[]): Answer => {
      const [cmd] = args;
      if (args[1] === "--help") return missing.includes(cmd as string) ? { exit: 2 } : { exit: 0, stdout: help };
      if (cmd === "ping") return pingOf();
      if (cmd === "state") return { exit: 0, stdout: liveArrangementA.text };
      return { ...ok, stdout: mutationLine.text.replace('"dryRun":false', '"dryRun":true') };
    };
    const hard = setup(answer(["zone", "seat"]));
    const checks = kokoPreflight(hard.koko);
    expect(checks.map((c) => c.name)).toEqual(["koko-ping", "koko-state", "koko-capabilities", "koko-dry-run"]);
    const results = await Promise.all(checks.map((c) => c.run()));
    expect(results[0]).toEqual({ ok: true, fact: "koko ping: app 0.4.0 (57), protocol 1" });
    expect(results[1]).toEqual({ ok: true });
    expect(results[2]).toEqual({ ok: false, refusal: "the installed koko lacks `koko zone` (cli-evolution Issue 05 with 09)", fix: "install a build that has it" });
    expect(results[3]).toEqual({ ok: true });
    expect(hard.args()).toContainEqual(["switch", "--json", "--dry-run", "1", "--display", "main"]);

    const soft = setup(answer(["seat"]));
    const [, , caps] = kokoPreflight(soft.koko);
    expect(await caps?.run()).toEqual({ ok: true, fact: "koko lacks `koko seat` (cli-evolution Issue 13); the scenarios that need it SKIP" });
    const noSwap = setup(answer(["swap"]));
    expect(await kokoPreflight(noSwap.koko)[2]?.run()).toEqual({ ok: true, fact: "koko lacks `koko swap` (workspace-move-swap Issue 01); the scenarios that need it SKIP" });
    const noRenumber = setup(answer(["renumber"]));
    expect(await kokoPreflight(noRenumber.koko)[2]?.run()).toEqual({ ok: true, fact: "koko lacks `koko renumber` (workspace-move-swap Issue 04); the scenarios that need it SKIP" });
    const needsSeat = scenario({
      id: "presets-02",
      title: "Seats",
      story: "s",
      catches: "c",
      tags: [],
      needs: { cli: ["seat"] },
      start: nothing(),
      mayMove: [],
      context: () => ({}),
      steps: [{ text: "seat", driver: "cli", why: "w", run: async () => {}, checks: [] }],
      never: [],
      leaves: "l",
    });
    const [r] = await runScenarios([needsSeat], { clock: soft.clock, ports: {}, spawns: () => 0, runDir: "/tmp", unmet: (n) => soft.koko.unmet(n?.cli) });
    expect(r?.status).toBe("SKIP");
    expect(r?.reason).toBe("the installed koko lacks `koko seat` (cli-evolution Issue 13); install a build that has it");

    const untrusted = setup((args) => (args[0] === "ping" ? pingOf({ trust: "untrusted" }) : { exit: 0 }));
    expect(await kokoPreflight(untrusted.koko)[0]?.run()).toEqual({ ok: false, refusal: "koko ping says ready true, trust untrusted", fix: "grant koko.spaces Accessibility in System Settings › Privacy & Security, then wait until it is ready" });
  });

  test("EXIT_OF equals the code-to-exit table copied from KokoCommandTests", () => {
    expect(EXIT_OF).toEqual(exitTable() as typeof EXIT_OF);
  });
});
