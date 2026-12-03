// Fix round 3 (CRITIQUE3 P0-2): every library text line with its binding — for the authoring test (test/fix3.test.ts)
// and the review tool. A line is BOUND when it (or a node / list item above it) carries `example`, `hint` or a positive
// `requires`, or it sits in a `by_fact` override whose condition has a positive fact. Vertical filters do not bind (a
// derma line still has to be true for the derma clinic).
import { RAW_LIBRARY } from "./index.ts";
import { type LibLine, walk } from "../draftlines.ts";
export type { LibLine };

/** Every text line of the library as authored (before the automatic marks): designs, whole-site templates (every
 * page, header and footer; not the legal privacy page), landings. */
export function* libraryLines(): Generator<LibLine> {
  const secs = (dr: unknown) => { const o = (dr ?? {}) as Obj; return [o.header, ...(Array.isArray(o.sections) ? o.sections : []), o.footer]; };
  for (const t of RAW_LIBRARY) {
    for (const d of t.designs) yield* walk(d.section, `design ${d.key}`, "", false);
    for (const tpl of t.templates) for (const pg of tpl.pages) {
      if (pg.slug === "privacy") continue;
      for (const s of secs(pg.draft)) yield* walk(s, `template ${tpl.key}/${pg.slug || "home"}`, "", false);
    }
    for (const l of t.landings) for (const s of secs(l.draft)) yield* walk(s, `landing ${l.key}`, "", false);
  }
}
