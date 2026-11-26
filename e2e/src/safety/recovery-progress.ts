// The restore document records each recovery attempt alongside the original run obligations.
// The stage list is frozen at the first replay. Missing or changed targets cannot disappear on retry.
import { createHash } from "node:crypto";
import type { PlanStep, RestoreDoc, RestoreFile } from "./restore";

type State = "ready" | "started" | "verified" | "repair" | "accept" | "warning";
export type StageRecord = { id: string; target: string; binding: string; state: State };
export type RecoveryEvent = { at: string; stage: string; state: State | "attempt" | "failed"; detail: string };
export class RecoveryWriteError extends Error {}
export type Progress = { runId: string; ambiguousOrigin?: true; stages: StageRecord[] | null; history: RecoveryEvent[] };
export const newProgress = (runId: string): Progress => ({ runId, stages: null, history: [] });

export function stageId(s: PlanStep): string {
  switch (s.kind) {
    case "macos-setting": return `${s.kind}:${s.entry.domain}.${s.entry.key}`;
    case "relaunch-app": return `${s.kind}:${s.entry.bundleId}`;
    case "caffeinate": return `${s.kind}:${s.pid}`;
    case "run-temp": return `${s.kind}:${s.path}`;
    default: return s.kind;
  }
}

function stageBinding(s: PlanStep): string {
  const { text, ...target } = s;
  // Retirement's destination can acquire the "-incomplete" suffix on standalone recovery.
  const data = s.kind === "retire" ? s.kind : target;
  return createHash("sha256").update(JSON.stringify(data)).digest("hex");
}

export const optional = (s: PlanStep): boolean => ["close-windows", "quit-apps", "caffeinate", "run-temp"].includes(s.kind);
export type Resolution = { runId: string; stage: string; choice: "repair" | "accept"; reason: string };

export class RecoveryProgress {
  readonly stages: StageRecord[];
  private progress: Progress;
  constructor(readonly doc: RestoreDoc, readonly plan: PlanStep[], private readonly save: (p: Progress) => void, readonly standalone = false) {
    if (doc.schema !== 1 && doc.schema !== 2) throw new Error("unknown restore document version");
    const legacy = doc.schema === 1 || doc.progress?.ambiguousOrigin === true || doc.progress === undefined || (doc.filesRestored && doc.progress.stages === null);
    const progress = doc.progress ?? (legacy ? newProgress(doc.runId) : undefined);
    if (!progress || progress.runId !== doc.runId || !Array.isArray(progress.history) ||
        !(progress.stages === null || Array.isArray(progress.stages))) throw new Error("missing or invalid recovery evidence");
    if (progress.stages === null && (progress.history.length || (!legacy && doc.filesRestored))) throw new Error("missing stage records after recovery started");
    this.progress = legacy ? { ...progress, ambiguousOrigin: true } : progress;
    this.stages = plan.map((s) => {
      const record: StageRecord = { id: stageId(s), target: s.text, binding: stageBinding(s), state: legacy && s.kind !== "retire" ? "started" : "ready" };
      if (progress.stages === null) return record;
      const old = progress.stages.find((r) => r.id === record.id);
      if (!old || old.binding !== record.binding || !["ready", "started", "verified", "repair", "accept", "warning"].includes(old.state)) {
        throw new Error(`recovery evidence changed for ${record.id}: inspect restore.json and the backup before proceeding`);
      }
      const evidence = progress.history.findLast((e) => e.stage === record.id && e.state !== "failed" && e.state !== "attempt");
      if ((evidence?.state ?? record.state) !== old.state || (old.state === "warning" && !optional(s))) {
        throw new Error(`inconsistent recovery history for ${record.id}`);
      }
      return { ...old };
    });
    if (new Set(this.stages.map((s) => s.id)).size !== this.stages.length ||
        (progress.stages !== null && progress.stages.length !== this.stages.length)) throw new Error("recovery targets differ from the recorded obligations");
  }

  static for(file: RestoreFile, plan: PlanStep[], standalone = false): RecoveryProgress {
    return new RecoveryProgress(file.doc, plan, (progress) => file.record({ progress }), standalone);
  }

  state(s: PlanStep): State { return this.stages.find((r) => r.id === stageId(s))!.state; }

  /** Persist first, so failed completion recording leaves the previous durable intent in force. */
  note(stage: string, state: RecoveryEvent["state"], detail: string): void {
    const stages = this.stages.map((r) => r.id === stage && state !== "failed" && state !== "attempt" ? { ...r, state } : r);
    const history = [...this.progress.history, { at: new Date().toISOString(), stage, state, detail }];
    const next = { ...this.progress, stages, history };
    try { this.save(next); } catch (e) { throw new RecoveryWriteError(`could not record ${stage} ${state}: ${String(e)}`); }
    this.progress = next;
    this.stages.splice(0, this.stages.length, ...stages);
  }

  lastDetail(id: string): string | undefined {
    return this.progress.history.findLast((e) => e.stage === id)?.detail;
  }

  manual(s: PlanStep): string {
    return `Inspect ${this.doc.runId}'s pending/restore.json, backup/ and displaced/ for ${s.text}. After manual repair or explicit acceptance: bun run e2e:restore --resolve ${this.doc.runId} ${stageId(s)} repair "reason or evidence" (or use accept to keep the current state)`;
  }

  resolve(r: Resolution): void {
    const s = this.plan.find((s) => stageId(s) === r.stage);
    if (r.runId !== this.doc.runId || !s || optional(s) || s.kind === "retire" ||
        !["ready", "started"].includes(this.state(s)) || !r.reason.trim()) throw new Error("specify this run and one unresolved essential stage with a reason");
    this.note(r.stage, r.choice, r.reason);
  }
}
