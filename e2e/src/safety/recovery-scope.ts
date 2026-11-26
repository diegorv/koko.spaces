// Only replay and local cleanup of a captured resource run here. AsyncLocalStorage keeps a suspended
// experiment in its original context even if it resumes while cleanup is awaiting an external driver.
import { AsyncLocalStorage } from "node:async_hooks";

const recovery = new AsyncLocalStorage<{ active: boolean; phase: "local" | "replay" }>();
export const isRecovering = (): boolean => recovery.getStore()?.active === true;

/** Replay failures belong to the teardown report, after the experimental run has ended. */
export const inFinalReplay = (): boolean => isRecovering() && recovery.getStore()?.phase === "replay";

export function recover<T>(action: () => Promise<T>, phase: "local" | "replay" = "local"): Promise<T> {
  const scope = { active: true, phase };
  return recovery.run(scope, async () => {
    try {
      return await action();
    } finally {
      scope.active = false;
    }
  });
}

/** Always attempt cleanup. If the experiment failed, its error remains the one the runner sees. */
export async function withCleanup<T>(body: () => Promise<T>, cleanup: () => Promise<unknown>): Promise<T> {
  let result: T;
  try {
    result = await body();
  } catch (e) {
    try {
      await recover(cleanup);
    } catch {
      // Preserve the error that interrupted the experiment.
    }
    throw e;
  }
  await recover(cleanup);
  return result;
}
