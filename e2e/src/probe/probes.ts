// The probe table of `bun run e2e:probe` (Issue 07): the facts the designs could not check, answered once on
// the owner's Mac (spec, Probe run), in the order the Issue's table lists them. Each probe lives in
// probes/<id>-<slug>.ts.
import type { Probe } from "./kit";
import { p01 } from "./probes/p01-carbon-hotkeys-from-flags-only-events";
import { p02 } from "./probes/p02-hid-idle-under-synthetic-input";
import { p03 } from "./probes/p03-unsaved-work-marks";
import { p04 } from "./probes/p04-build-panel-ax-tree";
import { p05 } from "./probes/p05-hud-text-by-ax";
import { p06 } from "./probes/p06-status-item-per-display";
import { p07 } from "./probes/p07-grab-points-per-app";
import { p08 } from "./probes/p08-open-b-vs-dock-click";
import { p09 } from "./probes/p09-minimum-widths";
import { p10 } from "./probes/p10-where-apps-reopen";
import { p11 } from "./probes/p11-chrome-new-window-in-owners-chrome";
import { p12 } from "./probes/p12-state-latency-after-launch";
import { p13 } from "./probes/p13-pid-posted-text-reaches-prompt";
import { p14 } from "./probes/p14-drag-pacing-near-divider";
import { p15 } from "./probes/p15-screensaver-and-lock";
import { x1 } from "./probes/x1-shift-as-real-key";
import { x2 } from "./probes/x2-window-ids-against-cg";
import { x3 } from "./probes/x3-focus-latency";
import { x4 } from "./probes/x4-the-inset";
import { x5 } from "./probes/x5-events-log-counts";
import { x6 } from "./probes/x6-screenshot-index";

export * from "./kit";

/** The order of the table in Issue 07: P01–P15, then X1–X6. */
export const probes: Probe[] = [p01, p02, p03, p04, p05, p06, p07, p08, p09, p10, p11, p12, p13, p14, p15, x1, x2, x3, x4, x5, x6];
