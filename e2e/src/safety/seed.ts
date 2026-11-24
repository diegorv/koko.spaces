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

/** The accordion templates `--only` rebuilds need (R3 §2.5); zones from `BuiltInTemplates.all`. */
export const defaultSeedTemplates: SeedTemplate[] = [
  { name: "e2e Dev ↕", zones: [{ x: 0, y: 0, w: 0.5, h: 1 }, { x: 0.5, y: 0, w: 0.5, h: 1 }], accordions: [{ zone: 2, direction: "vertical" }] },
  { name: "e2e Full ↔", zones: [{ x: 0, y: 0, w: 1, h: 1 }], accordions: [{ zone: 1, direction: "horizontal" }] },
  {
    name: "e2e Priority 1↔",
    zones: [{ x: 0, y: 0, w: 0.6, h: 1 }, { x: 0.6, y: 0, w: 0.4, h: 0.5 }, { x: 0.6, y: 0.5, w: 0.4, h: 0.5 }],
    accordions: [{ zone: 1, direction: "horizontal" }],
  },
];

/** `owner` is the owner's parsed settings.json, or null when it had none. 0 is koko's built-in "no inset". */
export function seedSettings(owner: unknown, templates: SeedTemplate[] = defaultSeedTemplates): { settings: Record<string, unknown>; seed: SeedFacts } {
  const o = typeof owner === "object" && owner !== null ? (owner as Record<string, unknown>) : {};
  const barTopInset = typeof o.barTopInset === "number" && Number.isFinite(o.barTopInset) ? o.barTopInset : 0;
  const focusBorderColor = typeof o.focusBorderColor === "string" ? o.focusBorderColor : null;
  const settings: Record<string, unknown> = { schemaVersion: 1, barTopInset };
  if (focusBorderColor !== null) settings.focusBorderColor = focusBorderColor;
  settings.templates = templates;
  return { settings, seed: { barTopInset, focusBorderColor } };
}
