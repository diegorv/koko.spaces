// agent-desktop 1.3.1, headless only (D1 §2d; research 06 §1-§5): koko's status menu, its panels, AXPress
// on their controls, the Dock items' bounds, and screenshots for the report. Its argv is built only from
// `allowedVerbs`; the input verbs and the headed mode, which move the real cursor and take focus, are never
// built here, and core/guard.ts refuses them too.
import { mkdirSync } from "node:fs";
import { join } from "node:path";
import type { Proc, RunResult } from "../core/proc";
import type { KhDisplay, KhRect } from "./kh-types";

export const allowedVerbs = ["snapshot", "find", "click", "screenshot", "status", "list-displays"] as const;
type Verb = (typeof allowedVerbs)[number];

const bin = "agent-desktop";
const app = "koko.spaces";
const callMs = 10_000;
const safeRetries = 2;

/** agent-desktop's structured error (exit 1); `retry` is its `error.disposition.retry`. */
export class DesktopError extends Error {
  constructor(
    readonly code: string,
    message: string,
    readonly retry: string | null,
  ) {
    super(`agent-desktop ${code}: ${message}`);
    this.name = "DesktopError";
  }
}
/** Exit 2, an argument error, or output that is not the envelope: the harness asked wrongly. */
export class DesktopHarnessBug extends Error {
  constructor(message: string) {
    super(message);
    this.name = "DesktopHarnessBug";
  }
}

/** One AX node of a snapshot; only the fields the suite reads. */
export type DesktopNode = {
  ref_id?: string;
  role?: string;
  name?: string;
  shortcut?: string;
  bounds?: { x: number; y: number; width: number; height: number };
  children?: DesktopNode[];
};

/** `display`: the screen name a shown workspace's row ends with ("    on Alienware"); null when hidden. */
export type MenuRow = { name: string; windows: number; number: number | null; display: string | null };
/** The section for the focused display's workspace: its header `<workspace> · on <display>`, then its rows' names. */
export type MenuSection = { workspace: string; display: string; rows: string[] };
/** A Debug › Tracked windows row without its title, which never reaches the report or the harness log (R3 S3-10). */
export type TrackedRow = { app: string; windowID: number; workspace: string };
/** `labels`: the status item's AX label, "koko.spaces, <label>" (`StatusMenuModel.accessibilityLabel`). */
/** `deleteSubmenu`: whether a "Delete Workspace" node shows; koko's menu has none, so true means an old koko build. */
export type Menu = { workspaces: MenuRow[]; section: MenuSection | null; deleteSubmenu: boolean; tracked: TrackedRow[]; labels: string[] };

type Envelope = { ok: boolean; command?: string; data?: unknown; error?: { code?: string; message?: string; disposition?: { retry?: string } } };

const isNode = (v: unknown): v is DesktopNode => typeof v === "object" && v !== null && !Array.isArray(v);
const childrenOf = (n: DesktopNode): DesktopNode[] => (Array.isArray(n.children) ? n.children.filter(isNode) : []);

/** The snapshot's root: `data.tree` (research 06 §1), or `data` itself. */
function rootOf(data: unknown): DesktopNode | null {
  if (!isNode(data)) return null;
  const tree = (data as { tree?: unknown }).tree;
  return isNode(tree) ? tree : data;
}

function* walk(n: DesktopNode): Generator<DesktopNode> {
  yield n;
  for (const c of childrenOf(n)) yield* walk(c);
}

// `StatusMenuModel.WorkspaceRow.title`: "Workspace 4 · empty", or "Workspace 2 · 2 windows    on Alienware".
const workspaceRow = /^(.+) · (?:(\d+) windows?|empty)(?: {4}on (.+))?$/;
const sectionHeader = /^(.+) · on (.+)$/;
const sectionRows = new Set(["Arrange on Screen…", "Rename…", "Delete…"]);

/** The digit of a ⌃⌥⌘n shortcut ("ctrl+alt+cmd+2", "⌃⌥⌘2"), the only place a workspace row carries its number (R2 B11). */
function shortcutDigit(shortcut: string | undefined): number | null {
  const m = /(\d)$/.exec(shortcut ?? "");
  return m === null ? null : Number(m[1]);
}

/** `app · title · windowID · workspace` (DebugWindowList.swift); the title may itself hold " · ". */
function trackedRow(name: string): TrackedRow | null {
  const parts = name.split(" · ");
  if (parts.length < 4) return null;
  for (let i = parts.length - 2; i >= 2; i--) {
    if (/^\d+$/.test(parts[i] as string)) return { app: parts[0] as string, windowID: Number(parts[i]), workspace: parts.slice(i + 1).join(" · ") };
  }
  return null;
}

/** The status menu as the suite reads it: workspace rows, the focused workspace's section, the Debug rows and the item's label. */
export function parseMenu(data: unknown): Menu {
  const root = rootOf(data);
  const menu: Menu = { workspaces: [], section: null, deleteSubmenu: false, tracked: [], labels: [] };
  if (root === null) return menu;
  const inside = new Set<DesktopNode>();
  for (const n of walk(root)) {
    const name = n.name ?? "";
    if (/^koko\.spaces(, |$)/.test(name)) menu.labels.push(name);
    if (name === "Delete Workspace") menu.deleteSubmenu = true;
    if (name === "Debug") {
      for (const row of [...walk(n)].slice(1)) {
        inside.add(row);
        const t = trackedRow(row.name ?? "");
        if (t !== null) menu.tracked.push(t);
      }
    } else if (!inside.has(n)) {
      const m = workspaceRow.exec(name);
      const h = m === null ? sectionHeader.exec(name) : null;
      if (m !== null) menu.workspaces.push({ name: m[1] as string, windows: m[2] === undefined ? 0 : Number(m[2]), number: shortcutDigit(n.shortcut), display: m[3] ?? null });
      // A SwiftUI Section draws its header as a disabled item, its rows after it or under it.
      else if (h !== null) menu.section = { workspace: h[1] as string, display: h[2] as string, rows: [] };
      else if (menu.section !== null && sectionRows.has(name)) menu.section.rows.push(name);
    }
  }
  return menu;
}

const sameRect = (a: { x: number; y: number; w: number; h: number }, b: { x: number; y: number; width: number; height: number }): boolean =>
  Math.abs(a.x - b.x) <= 1 && Math.abs(a.y - b.y) <= 1 && Math.abs(a.w - b.width) <= 1 && Math.abs(a.h - b.height) <= 1;

export type Desktop = ReturnType<typeof createDesktop>;

/** `runsDir` is the reports folder, `~/Library/Application Support/koko-spaces-e2e/runs` (safety/paths.ts). */
export function createDesktop(d: { proc: Proc; runsDir: string; runId: string }) {

  function envelope(r: RunResult): Envelope {
    try {
      const v: unknown = JSON.parse(r.stdout);
      if (isNode(v) && typeof (v as { ok?: unknown }).ok === "boolean") return v as Envelope;
    } catch {
      // Falls through to the harness bug below.
    }
    throw new DesktopHarnessBug(`agent-desktop ${r.argv.slice(1).join(" ")} exited ${r.exit} without its envelope`);
  }

  /** One call; an error whose disposition says `retry: "safe"` (not delivered) is repeated, at most twice. */
  async function call(verb: Verb, args: string[]): Promise<unknown> {
    for (let attempt = 0; ; attempt++) {
      const r = await d.proc.run([bin, verb, ...args], { timeoutMs: callMs });
      if (r.timedOut) throw new DesktopError("TIMEOUT", `${verb} did not answer in ${callMs / 1000} s`, null);
      if (r.exit === 2) throw new DesktopHarnessBug(`agent-desktop ${verb} ${args.join(" ")}: argument error`);
      const e = envelope(r);
      if (r.exit === 0 && e.ok) return e.data;
      const code = e.error?.code ?? "UNKNOWN";
      const retry = e.error?.disposition?.retry ?? null;
      if (retry !== "safe" || attempt >= safeRetries || code === "STALE_REF") throw new DesktopError(code, e.error?.message ?? "", retry);
    }
  }

  /** koko's window with this title in a fresh interactive snapshot, or null. */
  async function panel(title: string): Promise<DesktopNode | null> {
    const root = rootOf(await call("snapshot", ["--app", app, "-i"]));
    if (root === null) return null;
    return [...walk(root)].find((n) => n.role === "window" && n.name === title) ?? null;
  }

  return {
    async menu(): Promise<Menu> {
      return parseMenu(await call("snapshot", ["--app", app, "--surface", "menu-bar-extras", "-i"]));
    },

    panel,

    /**
     * AXPress on the control named `name` in koko's window `within`, by a ref from a snapshot this call took;
     * with `group`, only inside the node of that name (both zone pickers have a "↕" segment, P04).
     */
    async press(name: string, within: string, group?: string): Promise<void> {
      for (let fresh = 0; ; fresh++) {
        const w = await panel(within);
        if (w === null) throw new DesktopError("WINDOW_NOT_FOUND", `koko shows no window titled ${within}`, null);
        const scope = group === undefined ? w : [...walk(w)].find((n) => n.name === group);
        if (scope === undefined) throw new DesktopError("ELEMENT_NOT_FOUND", `no group named ${group} in ${within}`, null);
        const ref = [...walk(scope)].find((n) => n.name === name && typeof n.ref_id === "string")?.ref_id;
        if (ref === undefined) throw new DesktopError("ELEMENT_NOT_FOUND", `no control named ${name} in ${group ?? within}`, null);
        try {
          await call("click", [ref]);
          return;
        } catch (e) {
          // Refs die on any UI change; one fresh snapshot is allowed.
          if (!(e instanceof DesktopError) || e.code !== "STALE_REF" || fresh >= 1) throw e;
        }
      }
    },

    find(o: { role?: string; name?: string; exact?: boolean; first?: boolean }): Promise<unknown> {
      const args = ["--app", app];
      if (o.role !== undefined) args.push("--role", o.role);
      if (o.name !== undefined) args.push("--name", o.name);
      if (o.exact === true) args.push("--exact");
      if (o.first === true) args.push("--first");
      return call("find", args);
    },

    /** `<runsDir>/<runId>/shots/<name>.png`, of the display whose list-displays bounds match its frame. */
    async shot(name: string, display: KhDisplay): Promise<string> {
      const listed = await call("list-displays", []);
      const bounds = Array.isArray(listed) ? listed.map((x) => (x as { bounds?: { x: number; y: number; width: number; height: number } }).bounds) : [];
      const index = bounds.findIndex((b) => b !== undefined && sameRect(display.frame, b));
      if (index === -1) throw new DesktopError("DISPLAY_NOT_FOUND", `agent-desktop lists no display at ${JSON.stringify(display.frame)}`, null);
      const dir = join(d.runsDir, d.runId, "shots");
      mkdirSync(dir, { recursive: true });
      const path = join(dir, `${name}.png`);
      await call("screenshot", [path, "--screen", String(index)]);
      return path;
    },

    /**
     * A Dock item's frame in CG points, or null. The snapshot runs in a session of its own, which core/guard.ts
     * allows for this read only, so no press of its refs can follow.
     */
    async dockItem(name: string): Promise<KhRect | null> {
      const root = rootOf(await call("snapshot", ["--app", "Dock", "--surface", "dock", "--include-bounds", "--session", "koko-e2e-dock"]));
      const b = root === null ? undefined : [...walk(root)].find((n) => n.name === name && n.bounds !== undefined)?.bounds;
      return b === undefined ? null : { x: b.x, y: b.y, w: b.width, h: b.height };
    },

    /** The permissions part of `agent-desktop status`, for preflight. */
    async status(): Promise<{ accessibility: string; screenRecording: string; automation: string }> {
      const data = (await call("status", [])) as Record<string, unknown> | null;
      const p = (isNode(data?.permissions) ? data?.permissions : data) as Record<string, unknown> | null | undefined;
      const str = (v: unknown) => (typeof v === "string" ? v : "unknown");
      return { accessibility: str(p?.accessibility), screenRecording: str(p?.screen_recording), automation: str(p?.automation) };
    },
  };
}
