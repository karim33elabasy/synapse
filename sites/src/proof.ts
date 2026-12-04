// Spec 026 design gaps: the clinic's own proof (rating with its source, years since founding, treated cases, insurers,
// accreditations, branch photos) and the doctors' website profiles (portrait, credentials, languages, bio) as the
// widgets read them from the data snapshot. Everything here was entered by the owner: nothing is ever invented, and an
// empty part yields nothing (the widget hides the item).

import type { Ctx } from "./sections/common.ts";
import { dataTxt, digits } from "./sections/common.ts";
import type { Doctor, I18n, Proof } from "./types.ts";
import { isImagePath } from "./schema.ts";
import { sampleOf } from "./samples.ts";
import { isStock } from "./stock.ts";
import { textVertical } from "./honesty.ts";
import type { Stock } from "./stock.ts";

const L: Record<string, Record<string, string>> = {
  ar: { years: "سنة خبرة", yearsOne: "سنة", cases: "حالة اتعالجت", reviews: "تقييم", on: "على", since: "خبرة", speaks: "بيتكلم" },
  en: { years: "years of care", yearsOne: "year", cases: "cases treated", reviews: "reviews", on: "on", since: "Experience", speaks: "Speaks" },
};
const l = (c: Ctx) => L[c.lang] ?? L.en;
const fmt = (c: Ctx, n: number) => digits(c, n.toLocaleString("en-US", { maximumFractionDigits: 1 }));

/** The proof of the snapshot, or an empty object. */
export function proofOf(c: Ctx): Proof {
  const p = c.data.proof;
  return p && typeof p === "object" ? p : {};
}

/** The rating when the owner entered one (value 1–5, a source). */
export function ratingOf(c: Ctx): { value: string; count: string; source: string; url: string | null } | null {
  const r = proofOf(c).rating;
  if (!r || typeof r.value !== "number" || !(r.value >= 1 && r.value <= 5) || typeof r.source !== "string" || !r.source.trim()) return null;
  const count = typeof r.count === "number" && r.count > 0 ? fmt(c, r.count) : "";
  const url = typeof r.url === "string" && /^https:\/\/[^\s<>"]{4,300}$/.test(r.url) ? r.url : null;
  return { value: digits(c, r.value.toFixed(1)), count, source: r.source.trim().slice(0, 40), url };
}

/** Whole years since the founding year (≥ 1), at render time. */
export function yearsOf(c: Ctx, now = new Date()): number {
  const f = proofOf(c).founded;
  if (typeof f !== "number" || !Number.isInteger(f) || f < 1900) return 0;
  const y = now.getFullYear() - f;
  return y >= 1 ? y : 0;
}

export interface ProofItem { kind: "rating" | "years" | "cases"; value: string; label: string; stars?: boolean }

/** One proof item by kind, or null when the owner left it empty. */
export function proofItem(c: Ctx, kind: string): ProofItem | null {
  const t = l(c);
  if (kind === "rating") {
    const r = ratingOf(c);
    if (!r) return null;
    const label = r.count ? `${r.count} ${t.reviews} ${t.on} ${r.source}` : `${t.reviews} ${r.source}`;
    return { kind, value: r.value, label, stars: true };
  }
  if (kind === "years") {
    const y = yearsOf(c);
    return y ? { kind, value: fmt(c, y), label: y === 1 ? t.yearsOne : t.years } : null;
  }
  if (kind === "cases") {
    const k = proofOf(c).cases;
    if (!k || typeof k.value !== "number" || !(k.value >= 1)) return null;
    const label = (k.label && dataTxt(c, k.label)) || t.cases;
    // Fix round 5 (CRITIQUE5 P0-A): a landing's proof belongs to its own vertical — «12,000 ابتسامة رجعت» never sits
    // on a laser hair-removal page of a dental-and-skin clinic.
    const pv = (c.page as unknown as { draft?: { page?: { sells_vertical?: unknown } } }).draft?.page?.sells_vertical;
    const lv = typeof pv === "string" && k.label ? textVertical(Object.values(k.label).join(" ")) : null;
    if (lv && lv !== pv && !(pv === "general" && lv === "polyclinic")) return null;
    return { kind, value: fmt(c, k.value), label };
  }
  return null;
}

/** The proof items the owner filled, in the order rating → years → cases. */
export const proofItems = (c: Ctx): ProofItem[] => (["rating", "years", "cases"] as const).map((k) => proofItem(c, k)).filter((x): x is ProofItem => !!x);

/** Insurers or accreditations of the proof as `{name, logo}` rows. */
export function payersOf(c: Ctx, source: "insurers" | "accreditations"): { name: string; logo: string | null }[] {
  const p = proofOf(c);
  const logo = (v: unknown) => (isImagePath(v) && !sampleOf(v) ? v : null);
  if (source === "accreditations") {
    return (Array.isArray(p.accreditations) ? p.accreditations : []).flatMap((a) => {
      const name = a && typeof a === "object" ? dataTxt(c, a.name as I18n) : "";
      return name ? [{ name: name.slice(0, 80), logo: logo(a.logo) }] : [];
    });
  }
  return (Array.isArray(p.insurers) ? p.insurers : []).flatMap((a) => {
    const name = a && typeof a.name === "string" ? a.name.trim().slice(0, 40) : "";
    return name ? [{ name, logo: logo(a.logo) }] : [];
  });
}

/** A branch's photo from the proof (library picture or starter photo) and its focal point. */
export function branchPhoto(c: Ctx, id: string): { src: string | null; stock: Stock | null; fx: number; fy: number } | null {
  const bp = proofOf(c).branch_photos;
  const x = bp && typeof bp === "object" ? bp[id] : undefined;
  if (!x || typeof x !== "object") return null;
  const src = isImagePath(x.src) && !sampleOf(x.src) ? x.src : null;
  const stock = !src && isStock(x.stock) ? x.stock : null;
  if (!src && !stock) return null;
  return { src, stock, fx: focal(x.fx, 50), fy: focal(x.fy, 50) };
}

const focal = (v: unknown, d: number) => (typeof v === "number" && Number.isFinite(v) ? Math.max(0, Math.min(100, Math.round(v))) : d);

/** Classes placing a picture's focal point (`fx-0`…`fx-10`, steps of 10 %; css3.ts) — no inline style (CSP). */
export const focalCls = (fx: number, fy: number) => `fx-${Math.round(fx / 10)} fy-${Math.round(fy / 10)}`;

/** The doctor's portrait from the profile: a library picture, else a starter photo; with its focal point. */
export function doctorPhoto(d: Doctor): { src: string | null; stock: Stock | null; fx: number; fy: number } | null {
  const src = isImagePath(d.photo) && !sampleOf(d.photo) ? d.photo : null;
  const stock = !src && isStock(d.stock) ? d.stock : null;
  if (!src && !stock) return null;
  return { src, stock, fx: focal(d.fx, 50), fy: focal(d.fy, 35) };
}

/** Credentials lines of the profile in the page language (at most `max`). */
export function credsOf(c: Ctx, d: Doctor, max = 8): string[] {
  return (Array.isArray(d.creds) ? d.creds : []).map((x) => (x && typeof x === "object" ? dataTxt(c, x) : "")).filter(Boolean).slice(0, max);
}

/** «خبرة 18 سنة» from the profile's practising-since year. */
export function experienceOf(c: Ctx, d: Doctor, now = new Date()): string {
  const y = typeof d.since === "number" && Number.isInteger(d.since) ? now.getFullYear() - d.since : 0;
  if (y < 1) return "";
  const t = l(c);
  return c.lang === "ar" ? `${t.since} ${fmt(c, y)} ${y === 1 ? t.yearsOne : "سنة"}` : `${fmt(c, y)} ${y === 1 ? "year" : "years"} of experience`;
}

/** «بيتكلم: العربية · English». */
export function languagesOf(c: Ctx, d: Doctor): string {
  const list = (Array.isArray(d.langs) ? d.langs : []).filter((x) => typeof x === "string" && x.trim()).map((x) => x.trim().slice(0, 24)).slice(0, 6);
  return list.length ? `${l(c).speaks}: ${list.join(" · ")}` : "";
}

/** Every starter photo the data snapshot holds (doctor portraits, branch photos), for credits and the page's CSP. */
export function dataStocks(c: { data: { doctors: Doctor[]; proof?: Proof | null } }, which: { doctors: boolean; branches: boolean }): Stock[] {
  const out: Stock[] = [];
  if (which.doctors) for (const d of c.data.doctors) if (!isImagePath(d.photo) && isStock(d.stock)) out.push(d.stock);
  if (which.branches) {
    const bp = c.data.proof?.branch_photos;
    if (bp && typeof bp === "object") for (const x of Object.values(bp)) if (x && !isImagePath(x.src) && isStock(x.stock)) out.push(x.stock);
  }
  return out;
}
