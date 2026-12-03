// Fix round 3 (CRITIQUE3 P0-2): every library text line with its binding — for the authoring test (test/fix3.test.ts)
// and the review tool. A line is BOUND when it (or a node / list item above it) carries `example`, `hint` or a positive
// `requires`, or it sits in a `by_fact` override whose condition has a positive fact. Vertical filters do not bind (a
// derma line still has to be true for the derma clinic).
import { RAW_LIBRARY } from "./index.ts";
import { type LibLine, walk } from "../draftlines.ts";
import { serviceTagsIn } from "../honesty.ts";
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
    // A landing's own treatment (its `sells_match`) is bound by the page: it is held back on publish while the clinic
    // does not sell it (honesty.ts `heldLanding`).
    for (const l of t.landings) {
      const pg = (l.draft as Obj).page as Obj | undefined;
      const own = typeof pg?.sells_match === "string" ? serviceTagsIn(pg.sells_match) : [];
      for (const s of secs(l.draft)) yield* walk(s, `landing ${l.key}`, "", false, own);
    }
  }
}

/** Fix round 4 (CRITIQUE4 P0-2): lines that name a treatment («ابتسامة هوليوود», «فينير», «زراعة»…) without being
 * bound to the clinic selling it (`service:<tag>` in a requires / by_fact above them, or the landing's own treatment). */
export function unboundServiceLines(): (LibLine & { tags: string[] })[] {
  const out: (LibLine & { tags: string[] })[] = [];
  for (const l of libraryLines()) {
    const tags = serviceTagsIn(l.text).filter((t) => !l.svc.includes(t));
    if (tags.length && !l.exh) out.push({ ...l, tags });
  }
  return out;
}
