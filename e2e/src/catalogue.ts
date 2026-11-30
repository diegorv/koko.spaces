// The spec's Scenario catalogue (.scratch/real-e2e/spec.md), the one place the run order, the profiles and the
// minutes live. Titles are the spec's, word for word; minutes are the designers' estimates (R1 §2), and the two
// partial rows' quick minutes and the preflight and restore come from work/review/R1-realism.md §2.

export const profiles = ["quick", "day", "full"] as const;
export type Profile = (typeof profiles)[number];
/** The only profile that runs scenarios in part: such a scenario ends at its `t.cut("quick")`. */
export type Cut = "quick";

export type CatalogueRow = {
  order: number;
  id: string;
  title: string;
  min: number;
  profiles: Profile[];
  /** Set on the rows `quick` runs only up to their cut: the minutes of that part. */
  quickMin?: number;
};

const all: Profile[] = ["quick", "day", "full"];
const day: Profile[] = ["day", "full"];
const full: Profile[] = ["full"];

export const catalogue: CatalogueRow[] = [
  { order: 1, id: "build-01", title: "koko starts with nothing: two screens, nothing moves", min: 1, profiles: all },
  {
    order: 2,
    id: "day-01",
    title: "Morning: the coding desk on the big screen (Herdr left; GitHub Desktop and VS Code ↕ right); Claude alone on the laptop, then Chrome joins 50/50",
    min: 6.5,
    profiles: all,
    quickMin: 4.5,
  },
  { order: 3, id: "day-02", title: "A focus hour with Claude alone, back to 50/50; docs in a second Chrome window on the big screen", min: 5.5, profiles: day },
  { order: 4, id: "zones-01", title: "Fiddling with the split: give Chrome 60 %, overshoot to the edge, resize from the outer edge, ⇧-resize", min: 3, profiles: full },
  { order: 5, id: "day-03", title: "A call: WhatsApp and the shared Chrome page on the big screen, then everything goes home", min: 5, profiles: day },
  { order: 6, id: "day-04", title: "Notes on the laptop: KokoBrain and Claude side by side or stacked, Todoist in a corner, saved as a template", min: 5, profiles: day },
  { order: 7, id: "zones-02", title: "Rearranging by hand on the laptop: swap sides, a third window arrives, stack it, float it, drop it on the menu bar", min: 3, profiles: full },
  { order: 8, id: "presets-01", title: "The coding desk gets a review layout that pulls Chrome in, then goes back", min: 3.5, profiles: full },
  { order: 9, id: "presets-02", title: "My own templates: save the code split, use it on the laptop, rename, overwrite", min: 2.5, profiles: full },
  { order: 10, id: "presets-03", title: "VS Code always opens in Dev on the big screen; a rule beats an old seat", min: 3, profiles: full },
  {
    order: 11,
    id: "apps-01",
    title: "Apps quit and come back at awkward moments: evening quit, morning reopen, a reopen on the other screen, an app replacing another in its zone",
    min: 3.5,
    profiles: full,
  },
  {
    order: 12,
    id: "displays-01",
    title: "Two screens all day: each switches on its own, a click on the big screen's desktop, Dev and the docs go down to the laptop and back",
    min: 5,
    profiles: full,
  },
  { order: 13, id: "day-05", title: "Evening: find everything, minimize and hide, tidy up the call workspace, quit the day's apps and koko", min: 4, profiles: day },
  { order: 14, id: "koko-01", title: "Next morning and a crash: the desk comes back, seats still catch apps", min: 2.5, profiles: all, quickMin: 1.5 },
  {
    order: 15,
    id: "settings-01",
    title: "Appearance's Restore Defaults keeps my bar inset and border colour; a koko hotkey never types into an app; a hotkey another app holds is reported",
    min: 2,
    profiles: full,
  },
  { order: 16, id: "presets-04", title: "Planning in thirds: Halves → Thirds remap; a variant made before any window spreads them", min: 2.5, profiles: full },
  { order: 17, id: "displays-02", title: "The main display flipped and back: the first switch after it still works; displays sleep and wake at lunch", min: 3, profiles: full },
];

/** Every run's preflight and backup, and its restore, in minutes. */
export const preflightMin = 1.5;
export const restoreMin = 1.5;

/** A catalogue row in a run: `cut` is "quick" when the run ends it at its quick cut, null when it runs in full. */
export type PlannedRow = { row: CatalogueRow; cut: Cut | null };

export function profileRows(p: Profile): PlannedRow[] {
  return catalogue.filter((r) => r.profiles.includes(p)).map((row) => ({ row, cut: p === "quick" && row.quickMin !== undefined ? "quick" : null }));
}

export const rowMinutes = (r: PlannedRow): number => (r.cut === "quick" ? (r.row.quickMin ?? r.row.min) : r.row.min);

/** The run's minutes: the rows plus the preflight and the restore. */
export const planMinutes = (rows: PlannedRow[]): number => preflightMin + rows.reduce((n, r) => n + rowMinutes(r), 0) + restoreMin;
