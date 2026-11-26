// The night's one Edge call (specs/023 US3): growth_nightly makes a single _engine_call('nightly', 'meta-ads') and
// meta-ads runs the night's steps here, in order, each on its own: a step that throws or runs out of time never stops
// the next one, and the answer reports every step (ok, its totals or its error code, how long it took). Each step gets
// at most its own share of the time, and never more than what is left of the whole budget; a step reached with less
// than [MIN_STEP_MS] left is skipped and runs again the next night (pull ranges, waiting outcomes and readings stay
// due in the database).

export type NightStep = {
  name: string;
  /** The step's own cap; the step receives min(cap, time left). */
  capMs: number;
  run: (budgetMs: number) => Promise<unknown>;
};

export type StepReport = {
  name: string;
  ok: boolean;
  ms: number;
  result?: unknown;
  error?: string;
  skipped?: "no_time";
};

export type NightReport = { steps: StepReport[]; ms: number };

/** Less than this is not worth starting a step: it waits for the next night. */
export const MIN_STEP_MS = 3_000;

/** A short code for a step's failure (never a message that could carry data). */
function codeOf(e: unknown): string {
  const raw = e instanceof Error ? (e as Error & { code?: unknown }).code ?? e.message : e;
  const s = typeof raw === "string" ? raw : "error";
  return /^[a-z0-9_]{1,40}$/.test(s) ? s : "error";
}

export async function runNightly(steps: NightStep[], opts: { budgetMs: number; now?: () => number }):
  Promise<NightReport> {
  const now = opts.now ?? Date.now;
  const started = now();
  const deadline = started + opts.budgetMs;
  const out: StepReport[] = [];
  for (const step of steps) {
    const left = deadline - now();
    if (left < MIN_STEP_MS) {
      out.push({ name: step.name, ok: false, ms: 0, skipped: "no_time" });
      continue;
    }
    const t0 = now();
    try {
      const result = await step.run(Math.min(step.capMs, left));
      out.push({ name: step.name, ok: true, ms: now() - t0, result });
    } catch (e) {
      out.push({ name: step.name, ok: false, ms: now() - t0, error: codeOf(e) });
    }
  }
  return { steps: out, ms: now() - started };
}
