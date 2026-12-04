// Fix round 4 (CRITIQUE4 P1-6): a starter photo fits the clinic or it does not show. The library's starter photos
// (library/starter-photos.json) carry fit tags: `verticals` (the clinic verticals they suit, "any"), `face` (an
// identifiable face), `audience` (adult / child / any) and `retired`. At render time (honesty.ts prep), a starter photo
//  · that is retired (the dated archive look),
//  · that shows an identifiable face, in ANY slot (fix round 5, CRITIQUE5 P1-A, the owner's decision: a stock face
//    reads as the clinic's staff or patient wherever it sits — only hands, instruments, rooms, details, backs and
//    cropped figures show until the clinic uploads its own photos),
//  · that belongs to another vertical (a dental chair on a skin clinic), or
//  · that shows an adult-only consultation on a paediatric clinic
// is swapped for the best people-free photo of the same theme and vertical (another theme's, else nothing: the slot's
// art plate). A photo the owner picked themselves (photo search, not in the manifest) is never touched.
import manifest from "./library/starter-photos.json" with { type: "json" };
import { PHOTO_ALT, PHOTOS } from "./library/photos.ts";
import type { I18n } from "./types.ts";

interface Row { id: string; theme: string; people: boolean; face?: boolean; verticals?: string[]; audience?: string; retired?: string }
const ROWS = manifest.photos as Row[];
const BY_ID = new Map(ROWS.map((r) => [r.id, r]));

/** Whether a photo's verticals suit the clinic's (a polyclinic takes general, paediatric and physio pictures). */
function suits(r: Row, vertical: string): boolean {
  const v = r.verticals ?? ["any"];
  if (v.includes("any") || v.includes(vertical)) return true;
  if (vertical === "polyclinic") return v.some((x) => x === "general" || x === "pediatrics" || x === "physio");
  return vertical === "general" && v.includes("pediatrics") && r.audience !== "child";
}
function fits(r: Row, vertical: string, _hero: boolean): boolean {
  if (r.retired) return false;
  if (r.face) return false;
  if (vertical === "pediatrics" && r.people && r.audience === "adult") return false;
  return suits(r, vertical);
}

/** Options of a fit: `avoid` ids already placed on the page (fix round 6: a repeat does not fit), `reserve` ids that
 * show natively later on the page (never taken by a swap), `soft` ids to step away from only when another fitting
 * photo exists (another page's photos: About does not copy the home's pictures). */
export interface FitOpts { vertical: string; hero: boolean; theme?: string; avoid?: Set<string>; reserve?: Set<string>; soft?: Set<string> }

/**
 * The photo to show for a starter photo `id` in this clinic: `undefined` keep it, `null` none (the plate), else the
 * replacement id. Picks the same theme first, then a vertical-specific photo before an "any" one. Fix round 6
 * (CRITIQUE6 P1-2): a photo already on the page does not fit (the second slot gets the next fitting photo, else its
 * plate — never the same picture twice).
 */
export function fitPhoto(id: string, o: FitOpts): string | null | undefined {
  const r = BY_ID.get(id);
  if (!r) return undefined;
  const ok = fits(r, o.vertical, o.hero) && !o.avoid?.has(id);
  if (ok && !o.soft?.has(id)) return undefined;
  // People-free, or people without a face (a hand, a mouth crop); never an adult-only one on a paediatric clinic.
  const pool = ROWS.filter((x) => x.id !== id && !x.face && !x.retired && suits(x, o.vertical) && !(o.vertical === "pediatrics" && x.people && x.audience === "adult") &&
    !o.avoid?.has(x.id) && !o.reserve?.has(x.id) && !o.soft?.has(x.id) && PHOTOS[x.id]);
  const own = (x: Row) => (x.verticals ?? []).includes(o.vertical) || (o.vertical === "polyclinic" && (x.verticals ?? []).some((v) => v === "general" || v === "pediatrics" || v === "physio"));
  const score = (x: Row) => (x.theme === o.theme ? 0 : 2) + (own(x) ? 0 : 1);
  const best = pool.sort((a, b) => score(a) - score(b) || ROWS.indexOf(a) - ROWS.indexOf(b))[0];
  // A soft step-away only within the theme's own fitting photos; else the photo stays.
  if (ok) return best && best.theme === o.theme && own(best) === own(r) ? best.id : undefined;
  return best ? best.id : null;
}

/** Props of a node with a starter photo, fitted (stock and its alt text). */
export function fitStockProps(props: Record<string, unknown>, o: FitOpts): Record<string, unknown> {
  const st = props.stock as { id?: unknown } | undefined;
  if (!st || typeof st !== "object" || typeof st.id !== "string" || (typeof props.src === "string" && props.src)) return props;
  const to = fitPhoto(st.id, o);
  if (to === undefined) return props;
  const out = { ...props };
  const oldAlt = PHOTO_ALT[st.id] as I18n | undefined;
  const a = out.alt as I18n | undefined;
  const altWasStock = !a || (oldAlt && JSON.stringify(a) === JSON.stringify(oldAlt)) || /^(صورة العيادة|صورة توضيحية)$/.test(String(a.ar ?? ""));
  if (to === null) {
    delete out.stock;
    if (altWasStock) delete out.alt;
    return out;
  }
  out.stock = PHOTOS[to];
  if (altWasStock && PHOTO_ALT[to]) out.alt = PHOTO_ALT[to];
  o.avoid?.add(to);
  return out;
}
