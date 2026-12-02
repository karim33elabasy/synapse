// What the version history does with the app's answer to a rollback request (pure; unit-tested in test/phase_c.test.ts).
// The Flutter host answers `rolled_back`, `rollback_failed` with a code, or `rollback_failed` / `cancelled` when the
// owner dismissed the app's confirmation; a request with no answer is given up after ROLLBACK_TIMEOUT_MS.

export const ROLLBACK_TIMEOUT_MS = 60_000;

export type RollbackOutcome = "done" | "quiet" | "failed";

export function rollbackOutcome(m: { type: string; code?: string }): RollbackOutcome | null {
  if (m.type === "rolled_back") return "done";
  if (m.type !== "rollback_failed") return null;
  return m.code === "cancelled" ? "quiet" : "failed";
}
