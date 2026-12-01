// `koko state` at schema 11, typed and checked at the boundary (cli-evolution spec, Contract `koko state`;
// `Sources/KokoCore/ReadModel/ReadModel.swift`, whose `encode(to:)` writes every key and nil as `null`).

/** What koko printed is not what the Contract and the merged code say it prints. */
export class ContractDrift extends Error {
  constructor(message: string) {
    super(message);
    this.name = "ContractDrift";
  }
}

/** Points, origin at the main display's top-left, y down. */
export type Rect = { x: number; y: number; width: number; height: number };
export type Trust = "trusted" | "untrusted" | "revoked";
export type Accordion = "horizontal" | "vertical";

export type KDisplay = {
  id: string;
  isMain: boolean;
  frame: Rect;
  visibleFrame: Rect;
  /** The workspace's id, not its number. */
  activeWorkspace: number | null;
  activeWorkspaceNumber: number | null;
  name: string | null;
};
export type KWindow = {
  app: string | null;
  bundleId: string;
  display: string;
  /** koko's own record, not a frame read: a left-alone window and every window under show all read "shown". */
  visibility: "shown" | "parked";
  title: string | null;
  placement: "zone" | "free" | null;
  /** The zone's id, not its number. */
  zone: number | null;
  zoneNumber: number | null;
  key: number;
  windowID: number;
  pid: number;
  leftAlone: boolean;
};
export type KZone = { id: number; number: number; display: string | null; x: number; y: number; width: number; height: number; accordion: Accordion | null; apps: string[] };
export type KVariantZone = { accordion: Accordion | null; apps: string[]; height: number; number: number; width: number; x: number; y: number };
export type KVariant = { active: boolean; name: string; number: number; zones: KVariantZone[] };
/** A waiting place: never a provisional one. `app` is null when macOS gives no name, `title` before any title. */
export type KWaiting = { app: string | null; bundleId: string; title: string | null };
export type KWorkspace = {
  id: number;
  number: number | null;
  /** A slot of the active profile, connected or not; null for an unnumbered workspace, with no preference or no active profile. */
  preferredDisplay: string | null;
  name: string;
  windows: KWindow[];
  zones: KZone[];
  variants: KVariant[];
  /** By member id. From the file (`source: "file"`) it can list places past their validity. */
  waiting: KWaiting[];
};
export type KokoState = {
  schemaVersion: 11;
  source: "live" | "file";
  revision: string | null;
  pid: number | null;
  ready: boolean;
  trust: Trust | null;
  /** `targetDisplay`: never null while a main display exists (R2 C2). */
  focusedDisplay: string | null;
  showingAll: boolean;
  displays: KDisplay[];
  workspaces: KWorkspace[];
};

/** Reads a value at `path` or throws `ContractDrift` naming it. Shared by the koko driver's replies. */
export type Read<T> = (v: unknown, path: string) => T;

const drift = (want: string, path: string, v: unknown): never => {
  throw new ContractDrift(`${path || "the reply"} ${v === undefined ? "is missing" : `should be ${want}, got ${JSON.stringify(v)}`}`);
};
const typed =
  <T>(test: (v: unknown) => boolean, want: string): Read<T> =>
  (v, path) =>
    test(v) ? (v as T) : drift(want, path, v);

export const str: Read<string> = typed((v) => typeof v === "string", "a string");
export const num: Read<number> = typed((v) => typeof v === "number" && Number.isFinite(v), "a number");
export const bool: Read<boolean> = typed((v) => typeof v === "boolean", "true or false");
export const oneOf = <const V extends string | number>(...values: V[]): Read<V> => typed((v) => values.includes(v as V), values.map((x) => JSON.stringify(x)).join(" or "));
export const nullable =
  <T>(r: Read<T>): Read<T | null> =>
  (v, path) =>
    v === null ? null : r(v, path);
export const optional =
  <T>(r: Read<T>): Read<T | undefined> =>
  (v, path) =>
    v === undefined ? undefined : r(v, path);
export const arr =
  <T>(r: Read<T>): Read<T[]> =>
  (v, path) =>
    Array.isArray(v) ? v.map((x, i) => r(x, `${path}[${i}]`)) : drift("an array", path, v);
/** Only the listed keys are read; unknown keys are ignored. */
export const obj =
  <S extends Record<string, Read<unknown>>>(shape: S): Read<{ [K in keyof S]: ReturnType<S[K]> }> =>
  (v, path) => {
    if (typeof v !== "object" || v === null || Array.isArray(v)) return drift("an object", path, v);
    const o = v as Record<string, unknown>;
    const out: Record<string, unknown> = {};
    for (const [k, r] of Object.entries(shape)) {
      const value = r(o[k], path === "" ? k : `${path}.${k}`);
      if (value !== undefined) out[k] = value;
    }
    return out as { [K in keyof S]: ReturnType<S[K]> };
  };

/** Parses `text` as JSON, or throws `ContractDrift` saying what printed it. */
export function json(text: string, what: string): unknown {
  try {
    return JSON.parse(text);
  } catch {
    throw new ContractDrift(`${what} printed not JSON: ${text.slice(0, 200)}`);
  }
}

/** `r` over a parsed value, with `what` in front of any drift, for example `koko state: workspaces[0].id is missing`. */
export function readAs<T>(r: Read<T>, v: unknown, what: string): T {
  try {
    return r(v, "");
  } catch (e) {
    throw e instanceof ContractDrift ? new ContractDrift(`${what}: ${e.message}`) : e;
  }
}

const rect: Read<Rect> = obj({ x: num, y: num, width: num, height: num });
export const accordion: Read<Accordion | null> = nullable(oneOf("horizontal", "vertical"));
const display: Read<KDisplay> = obj({
  id: str,
  isMain: bool,
  frame: rect,
  visibleFrame: rect,
  activeWorkspace: nullable(num),
  activeWorkspaceNumber: nullable(num),
  name: nullable(str),
});
const window: Read<KWindow> = obj({
  app: nullable(str),
  bundleId: str,
  display: str,
  visibility: oneOf("shown", "parked"),
  title: nullable(str),
  placement: nullable(oneOf("zone", "free")),
  zone: nullable(num),
  zoneNumber: nullable(num),
  key: num,
  windowID: num,
  pid: num,
  leftAlone: bool,
});
const zone: Read<KZone> = obj({ id: num, number: num, display: nullable(str), x: num, y: num, width: num, height: num, accordion, apps: arr(str) });
const variantZone: Read<KVariantZone> = obj({ accordion, apps: arr(str), height: num, number: num, width: num, x: num, y: num });
const variant: Read<KVariant> = obj({ active: bool, name: str, number: num, zones: arr(variantZone) });
const waiting: Read<KWaiting> = obj({ app: nullable(str), bundleId: str, title: nullable(str) });
const workspace: Read<KWorkspace> = obj({
  id: num,
  number: nullable(num),
  preferredDisplay: nullable(str),
  name: str,
  windows: arr(window),
  zones: arr(zone),
  variants: arr(variant),
  waiting: arr(waiting),
});
const state: Read<KokoState> = obj({
  schemaVersion: oneOf(11),
  source: oneOf("live", "file"),
  revision: nullable(str),
  pid: nullable(num),
  ready: bool,
  trust: nullable(oneOf("trusted", "untrusted", "revoked")),
  focusedDisplay: nullable(str),
  showingAll: bool,
  displays: arr(display),
  workspaces: arr(workspace),
});

export function parseState(text: string): KokoState {
  const v = json(text, "koko state");
  const schema = (v as { schemaVersion?: unknown } | null)?.schemaVersion;
  if (schema !== 11) throw new ContractDrift(`koko state is schemaVersion ${JSON.stringify(schema)}; the suite reads schema 11`);
  return readAs(state, v, "koko state");
}

export const mainDisplay = (s: KokoState): KDisplay | undefined => s.displays.find((d) => d.isMain);
/** `activeWorkspace` is a workspace id, not its number (research 10 §3). */
export function shownWorkspace(s: KokoState, displayKey: string): KWorkspace | undefined {
  const id = s.displays.find((d) => d.id === displayKey)?.activeWorkspace;
  return id === null || id === undefined ? undefined : s.workspaces.find((w) => w.id === id);
}
export const workspaceByNumber = (s: KokoState, n: number): KWorkspace | undefined => s.workspaces.find((w) => w.number === n);
/** Matched exactly and case-insensitively, as the Contract's workspace selector does. */
export const workspaceByName = (s: KokoState, name: string): KWorkspace | undefined => s.workspaces.find((w) => w.name.toLowerCase() === name.toLowerCase());
export const windowByKey = (s: KokoState, key: number): KWindow | undefined => s.workspaces.flatMap((w) => w.windows).find((w) => w.key === key);
export const windowsOf = (s: KokoState, bundleId: string): KWindow[] => s.workspaces.flatMap((w) => w.windows).filter((w) => w.bundleId === bundleId);
export const zoneByNumber = (ws: KWorkspace, n: number): KZone | undefined => ws.zones.find((z) => z.number === n);
export const activeVariant = (ws: KWorkspace): KVariant | undefined => ws.variants.find((v) => v.active);
