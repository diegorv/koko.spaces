// The minimal settings.json a fresh koko starts with (owner decision 11). Only the owner's bar inset and
// border colour carry over, so koko's built-in hotkeys, padding 30, no variants, no app rules and no
// preferred displays apply. Keys and shapes are `UserSettings`' and `Template`'s
// (`Sources/KokoCore/Settings/UserSettings+Codable.swift`, `Sources/KokoCore/Zones/Template.swift`).

export type SeedTemplate = {
  name: string;
  zones: { x: number; y: number; w: number; h: number }[];
  accordions: { zone: number; direction: "horizontal" | "vertical" }[];
};

/** What the suite seeded: Issue 03's geometry oracle subtracts this inset, never koko's own. */
export type SeedFacts = { barTopInset: number; focusBorderColor: string | null };

/**
 * `owner` is the owner's parsed settings.json, or null when it had none. 0 is koko's built-in "no inset".
 * `templates` is the scenarios' `SEED_TEMPLATES` (`e2e/scenarios/fixtures.ts`) in a run.
 */
export function seedSettings(owner: unknown, templates: SeedTemplate[]): { settings: Record<string, unknown>; seed: SeedFacts } {
  const o = typeof owner === "object" && owner !== null ? (owner as Record<string, unknown>) : {};
  const barTopInset = typeof o.barTopInset === "number" && Number.isFinite(o.barTopInset) ? o.barTopInset : 0;
  const focusBorderColor = typeof o.focusBorderColor === "string" ? o.focusBorderColor : null;
  const settings: Record<string, unknown> = { schemaVersion: 1, barTopInset };
  if (focusBorderColor !== null) settings.focusBorderColor = focusBorderColor;
  settings.templates = templates;
  return { settings, seed: { barTopInset, focusBorderColor } };
}

const hyper = ["control", "option", "command"];
const key = (k: string, modifiers = hyper) => ({ key: k, modifiers });
/**
 * The keys koko's encoder writes that the seed leaves out, at their built-in values (`UserSettings.init`,
 * `HotkeySettings.init`, and their `+Codable` encoders). koko re-encodes the whole file on its first variants
 * write, so these appear in a correct koko's settings.json.
 */
export const KOKO_BUILT_IN = {
  focusBorderWidth: 3,
  accordionPadding: 30,
  hotkeys: {
    switchModifiers: hyper,
    sendModifiers: [...hyper, "shift"],
    zoneModifiers: hyper,
    newWorkspace: key("N"),
    buildMode: key("M"),
    showAll: key("0"),
    back: key("B"),
    cycle: key("C"),
    cycleVariant: key("L"),
    moveWorkspaceToNextDisplay: key("→", [...hyper, "shift"]),
    moveWorkspaceToPreviousDisplay: key("←", [...hyper, "shift"]),
    reorderWorkspaceRight: key("→"),
    reorderWorkspaceLeft: key("←"),
  },
  appRules: [],
  preferredDisplays: {},
};

/**
 * How koko's settings.json `now` drifted from the `seeded` one: a seeded value it changed, or a key it added at
 * a value other than its built-in one. `variants` is koko's to write; the colour's case and key order do not count.
 */
export function seedDrift(seeded: Record<string, unknown>, now: Record<string, unknown>): string[] {
  const problems: string[] = [];
  for (const [k, v] of Object.entries(seeded)) {
    // koko writes the colour as uppercase hex.
    const same = k === "focusBorderColor" ? String(now[k] ?? "").toUpperCase() === String(v).toUpperCase() : Bun.deepEquals(now[k], v);
    if (!same) problems.push(`${k} is ${JSON.stringify(now[k])}, seeded ${JSON.stringify(v)}`);
  }
  const builtIn: Record<string, unknown> = KOKO_BUILT_IN;
  for (const [k, v] of Object.entries(now)) {
    if (Object.hasOwn(seeded, k) || k === "variants") continue;
    if (k === "variantMirrorReceipt") {
      // Foundation encodes the mirror write's UUID as a hyphenated hexadecimal string.
      if (typeof v !== "string" || !/^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i.test(v) || v.length !== 36) {
        problems.push(`variantMirrorReceipt must be a UUID, got ${JSON.stringify(v)}`);
      }
      continue;
    }
    if (!Object.hasOwn(builtIn, k)) problems.push(`koko added ${k} ${JSON.stringify(v)}`);
    else if (!Bun.deepEquals(v, builtIn[k])) problems.push(`koko added ${k} ${JSON.stringify(v)}, not its built-in ${JSON.stringify(builtIn[k])}`);
  }
  return problems;
}
