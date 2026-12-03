// The publish-time honesty layer (spec 026 fix round, critique P0-3…P0-6): a template's sample content (prices, offers,
// quotes, stats, dates, payment chips, claims) and its authoring notes are visible in the editor and its preview — with
// a «مثال» badge — but never on the published page until the clinic edits or confirms them; claims render only from
// clinic data (`requires`), and copy can follow the clinic's vertical (`vertical`, `by_vertical`, I18n `v`).
//
// Common props, accepted on every node (validated in schema2.ts `checkCommon`):
//   example: true          sample content: badged in the editor / preview, dropped on publish
//   hint: true | I18n      true: the node is an editor-only note; a text map: an editor-only note attached to the node
//   requires: key | key[]  render only when the clinic data has every key (FACT_KEYS)
//   vertical: string[]     render only for these clinic verticals («!x» = every vertical but x)
//   by_vertical: {v: {…}}  prop overrides for the clinic's vertical (`other` = any vertical not listed)
//   collapse: "never"      a section that keeps its heading even when its widgets show nothing
// List items (any list prop) accept `example: true`; text maps accept `v: {<vertical>: {ar, en}}`.
//
// Pure: a pre-pass over the page trees (`prepDraft`), run once per render in `shared()`; markers for the renderer are
// private props starting with `__` (never stored, never validated).

import type { Node, PageDraftV2 } from "./catalog.ts";
import type { I18n, SiteData } from "./types.ts";

export const VERTICALS = ["dental", "derma", "pediatrics", "physio", "eye", "ivf", "general", "polyclinic"] as const;
export type Vertical = (typeof VERTICALS)[number];

/** Data keys a node may require. Aliases (the library's names) map to one fact. */
export const FACT_KEYS = [
  "rating", "years", "treated", "cases", "reviews", "insurers", "accreditations", "payments", "instalments", "offer",
  "whatsapp", "phone", "prices", "portrait", "doctors", "doctors:2", "branches:2", "hours", "logo",
] as const;
const ALIAS: Record<string, string> = { doctor_photo: "portrait", doctors2: "doctors:2", branches2: "branches:2", installments: "instalments" };
export const factKey = (k: string): string => ALIAS[k] ?? k;
export const isFactKey = (k: unknown): boolean => typeof k === "string" && (FACT_KEYS as readonly string[]).includes(factKey(k));

/** What each fact is, for the editor («بيظهر لما تضيف …») and the pre-publish list. */
export const FACT_LABEL: Record<string, I18n> = {
  rating: { ar: "تقييم العيادة (بيانات الثقة)", en: "the clinic's rating (trust data)" },
  years: { ar: "سنة التأسيس (بيانات الثقة)", en: "the founding year (trust data)" },
  treated: { ar: "عدد الحالات (بيانات الثقة)", en: "treated cases (trust data)" },
  cases: { ar: "حالة قبل وبعد بموافقة", en: "a before / after case with consent" },
  reviews: { ar: "رأي مريض بموافقته", en: "a patient review with consent" },
  insurers: { ar: "شركات التأمين (بيانات الثقة)", en: "insurers (trust data)" },
  accreditations: { ar: "الاعتمادات (بيانات الثقة)", en: "accreditations (trust data)" },
  payments: { ar: "طرق الدفع (بيانات الثقة)", en: "ways to pay (trust data)" },
  instalments: { ar: "التقسيط (بيانات الثقة)", en: "instalments (trust data)" },
  offer: { ar: "عرض بتاريخ نهاية", en: "an offer with an end date" },
  whatsapp: { ar: "رقم واتساب", en: "a WhatsApp number" },
  phone: { ar: "رقم تليفون", en: "a phone number" },
  prices: { ar: "أسعار الخدمات (وإظهارها)", en: "service prices (shown)" },
  portrait: { ar: "صورة دكتور", en: "a doctor's photo" },
  doctors: { ar: "دكتور على الموقع", en: "a doctor on the site" },
  "doctors:2": { ar: "دكتورين أو أكتر", en: "two doctors or more" },
  "branches:2": { ar: "فرعين أو أكتر", en: "two branches or more" },
  hours: { ar: "مواعيد الفروع", en: "branch hours" },
  logo: { ar: "شعار العيادة", en: "the clinic's logo" },
};

type Obj = Record<string, unknown>;
const isObj = (v: unknown): v is Obj => !!v && typeof v === "object" && !Array.isArray(v);
const str = (v: unknown) => (typeof v === "string" ? v : "");
const textOf = (m: unknown) => (isObj(m) ? Object.values(m).filter((x) => typeof x === "string").join(" ") : str(m));

// ------------------------------------------------------------------------------------------------ the clinic's vertical
const WORDS: [Vertical, RegExp][] = [
  ["ivf", /أطفال الأنابيب|حقن مجهري|خصوب|تأخر الإنجاب|عقم|\bivf\b|fertility/i],
  ["dental", /أسنان|اسنان|سنان|ضرس|تقويم|زراع(ة|ه) (ال)?أسنان|فينير|dental|dentist|tooth|teeth|orthodont|implant|veneer/i],
  ["eye", /عيون|رمد|ليزك|\beye|ophthalm|lasik|retina/i],
  ["physio", /علاج طبيعي|تأهيل|physio|rehab/i],
  ["pediatrics", /أطفال|اطفال|طفل|حديثي الولادة|pa?ediatric|kids|child|neonat/i],
  ["derma", /جلد|بشر[ةه]|ليزر|تجميل|بوتوكس|فيلر|derma|skin|laser|aesthetic|cosmetic|botox|filler/i],
];
const voteOf = (s: string): Vertical | null => {
  for (const [v, re] of WORDS) if (re.test(s)) return v;
  return null;
};

/** The clinic's vertical: the owner's setting, else the majority of its services' / doctors' specialties and its name. */
export function clinicVertical(data: SiteData, setting?: unknown): Vertical {
  if (typeof setting === "string" && (VERTICALS as readonly string[]).includes(setting)) return setting as Vertical;
  const votes = new Map<Vertical, number>();
  const add = (s: string, w: number) => {
    const v = voteOf(s);
    if (v) votes.set(v, (votes.get(v) ?? 0) + w);
  };
  add(textOf(data.clinic?.name), 3);
  for (const x of data.services ?? []) add(`${textOf(x.specialty)} ${textOf(x.name)}`, 1);
  for (const x of data.doctors ?? []) add(`${textOf(x.specialty)} ${textOf(x.title)}`, 1);
  const ranked = [...votes.entries()].sort((a, b) => b[1] - a[1]);
  if (!ranked.length) return "general";
  const total = ranked.reduce((n, x) => n + x[1], 0);
  // Three or more verticals and none holding half the votes: a polyclinic.
  if (ranked.length >= 3 && ranked[0][1] < total / 2) return "polyclinic";
  return ranked[0][0];
}

// ------------------------------------------------------------------------------------------------ facts
/** Every data key the clinic has (for `requires`): from the data snapshot and the site's own consented content. */
export function siteFacts(data: SiteData, drafts: PageDraftV2[]): Set<string> {
  const f = new Set<string>();
  const p = isObj(data.proof) ? data.proof as Obj : {};
  const r = isObj(p.rating) ? p.rating as Obj : null;
  if (r && typeof r.value === "number" && r.value >= 1 && r.value <= 5 && str(r.source).trim()) f.add("rating");
  if (typeof p.founded === "number" && p.founded >= 1900 && new Date().getFullYear() - p.founded >= 1) f.add("years");
  if (isObj(p.cases) && typeof (p.cases as Obj).value === "number" && ((p.cases as Obj).value as number) >= 1) f.add("treated");
  if (Array.isArray(p.insurers) && p.insurers.some((x) => isObj(x) && str(x.name).trim())) f.add("insurers");
  if (Array.isArray(p.accreditations) && p.accreditations.length) f.add("accreditations");
  if (Array.isArray(p.payments) && p.payments.some((x) => typeof x === "string" && x.trim())) f.add("payments");
  if (p.instalments === true) f.add("instalments");
  if (data.whatsapp) f.add("whatsapp");
  if (data.phone || (data.branches ?? []).some((b) => b.phone)) f.add("phone");
  if (data.show_prices && (data.services ?? []).some((s) => typeof s.price === "number" && s.price > 0)) f.add("prices");
  const docs = data.doctors ?? [];
  if (docs.length) f.add("doctors");
  if (docs.length >= 2) f.add("doctors:2");
  if (docs.some((d) => (typeof d.photo === "string" && d.photo) || isObj(d.stock))) f.add("portrait");
  if ((data.branches ?? []).length >= 2) f.add("branches:2");
  if ((data.branches ?? []).some((b) => Array.isArray(b.hours) && b.hours.length)) f.add("hours");
  if (data.clinic?.logo_url) f.add("logo");
  // The site's own content: consented quotes, consented before / after pairs, an owner offer with an end date.
  const walk = (n: unknown) => {
    if (!isObj(n)) return;
    const pr = isObj(n.props) ? n.props as Obj : {};
    if (n.type === "testimonials" && Array.isArray(pr.items) && pr.items.some((it) => isObj(it) && it.consented === true && it.example !== true && textOf(it.text).trim())) f.add("reviews");
    if (n.type === "before_after" && Array.isArray(pr.pairs) && pr.pairs.some((it) => isObj(it) && str(it.consent) && str(it.before) && str(it.after))) f.add("cases");
    if (n.type === "offer" && pr.example !== true && typeof pr.until === "string" && pr.until) f.add("offer");
    for (const c of Array.isArray(n.children) ? n.children : []) walk(c);
  };
  for (const d of drafts) for (const n of [d.header, ...(d.sections ?? []), d.footer]) walk(n);
  return f;
}

// ------------------------------------------------------------------------------------------------ the pre-pass
export type ExampleMode = "hide" | "badge" | "plain";
export interface Honesty {
  /** hide: the published page; badge: the editor and its preview; plain: thumbnails (examples shown, no badge). */
  examples: ExampleMode;
  vertical: Vertical;
  facts: Set<string>;
}

const requiresOf = (v: unknown): string[] => (typeof v === "string" ? [v] : Array.isArray(v) ? v.filter((x): x is string => typeof x === "string") : []).map(factKey);

/** Whether a `vertical` prop admits the clinic's vertical. */
export function verticalOk(v: unknown, mine: Vertical): boolean {
  const list = typeof v === "string" ? [v] : Array.isArray(v) ? v.filter((x): x is string => typeof x === "string") : [];
  if (!list.length) return true;
  const neg = list.filter((x) => x.startsWith("!")).map((x) => x.slice(1));
  const pos = list.filter((x) => !x.startsWith("!"));
  if (neg.includes(mine)) return false;
  return pos.length ? pos.includes(mine) || (mine === "polyclinic" && pos.includes("general")) : true;
}

/** A text map with vertical variants (`v`) → the variant of the clinic's vertical, else the base. */
function resolveV(m: Obj, mine: Vertical): Obj {
  const vv = isObj(m.v) ? m.v as Obj : null;
  const { v: _drop, ...base } = m;
  const pickV = vv ? (vv[mine] ?? (mine === "polyclinic" ? vv.general : undefined)) : undefined;
  return isObj(pickV) ? { ...base, ...pickV } : base;
}
/** Resolves `v` in every text map of a value (props, list items), recursively. */
function resolveTexts(v: unknown, mine: Vertical): unknown {
  if (Array.isArray(v)) return v.map((x) => resolveTexts(x, mine));
  if (!isObj(v)) return v;
  if ("v" in v && isObj(v.v)) return resolveV(v, mine);
  let out: Obj | null = null;
  for (const [k, x] of Object.entries(v)) {
    if (!x || typeof x !== "object") continue;
    const y = resolveTexts(x, mine);
    if (y !== x) (out ??= { ...v })[k] = y;
  }
  return out ?? v;
}

/** The props of a node for this clinic: `by_vertical` merged, text variants resolved. */
export function propsFor(props: Obj, mine: Vertical): Obj {
  let p = props;
  if (isObj(p.by_vertical)) {
    const bv = p.by_vertical as Obj;
    const over = bv[mine] ?? (mine === "polyclinic" ? bv.general : undefined) ?? bv.other;
    const { by_vertical: _bv, ...rest } = p;
    p = isObj(over) ? { ...rest, ...over } : rest;
  }
  return resolveTexts(p, mine) as Obj;
}

/** Private markers the renderer reads (never stored). */
export interface Marks {
  /** Sample content (badge in the editor). */
  __ex?: true;
  /** Editor-only node. */
  __hint?: true;
  /** Editor-only note attached to the node. */
  __note?: I18n;
  /** Missing data keys (badge in the editor). */
  __req?: string[];
  /** A section that lost content on publish (it may collapse). */
  __lost?: true;
  /** A column whose items all went (left out of its row). */
  __gone?: true;
}

const CONTAINER = new Set(["section", "row", "column"]);

/** One node for this render, or null when it does not render here. `lost` is set when publish drops content. */
function prep(n: Node, h: Honesty, lost: { v: boolean }): Node | null {
  const raw = (n.props ?? {}) as Obj;
  if (!verticalOk(raw.vertical, h.vertical)) return null;
  const props: Obj & Marks = { ...propsFor(raw, h.vertical) };
  delete props.vertical;
  const hide = h.examples === "hide";
  const missing = requiresOf(props.requires).filter((k) => !h.facts.has(k));
  delete props.requires;
  if (props.hint === true) {
    if (hide || h.examples === "plain") return null;
    props.__hint = true;
  } else if (isObj(props.hint)) {
    if (!hide && h.examples !== "plain") props.__note = props.hint as I18n;
  }
  delete props.hint;
  if (props.example === true) {
    if (hide) {
      lost.v = true;
      return null;
    }
    if (h.examples === "badge") props.__ex = true;
  }
  if (missing.length) {
    if (hide || h.examples === "plain") {
      lost.v = true;
      return null;
    }
    props.__req = missing;
  }
  // Example items of any list prop.
  for (const [k, v] of Object.entries(props)) {
    if (!Array.isArray(v) || !v.some((it) => isObj(it) && it.example === true)) continue;
    if (hide) {
      const kept = v.filter((it) => !(isObj(it) && it.example === true));
      props[k] = kept;
      lost.v = true;
    } else if (h.examples === "plain") {
      props[k] = v.map((it) => (isObj(it) && it.example === true ? (({ example: _e, ...rest }) => rest)(it) : it));
    }
  }
  const out: Node = { ...n, props };
  if (n.children) {
    if (n.type === "section") {
      const inner = { v: false };
      const kids = n.children.map((c) => prep(c, h, inner)).filter((c): c is Node => !!c);
      if (inner.v) props.__lost = true;
      if (!kids.length) {
        lost.v ||= inner.v;
        return null;
      }
      out.children = kids;
    } else if (n.type === "row") {
      // Columns stay in place (the row's layout counts them); a column that lost everything is marked `__gone`.
      const kids = n.children.map((c) => prep(c, h, lost) ?? { ...c, props: { ...(c.props ?? {}), __gone: true }, children: [] });
      if (kids.every((c) => (c.props as Marks | undefined)?.__gone)) return null;
      out.children = kids;
    } else {
      const kids = n.children.map((c) => prep(c, h, lost)).filter((c): c is Node => !!c);
      if (n.children.length && !kids.length) return null;
      out.children = kids;
    }
  }
  if (!CONTAINER.has(n.type) && out.children) delete out.children;
  return out;
}

/** A page draft for this render (header and footer included). */
export function prepDraft(d: PageDraftV2, h: Honesty): PageDraftV2 {
  const lost = { v: false };
  const one = (n: unknown) => (isObj(n) ? prep(n as unknown as Node, h, lost) ?? undefined : undefined);
  return {
    ...d,
    sections: (d.sections ?? []).map((s) => prep(s, h, { v: false })).filter((s): s is Node => !!s),
    ...(d.header ? { header: one(d.header) } : {}),
    ...(d.footer ? { footer: one(d.footer) } : {}),
  };
}

/** The label of a marker badge in the page language. */
export const EX_LABEL: Record<string, string> = { ar: "مثال", en: "Example" };
export const HINT_LABEL: Record<string, string> = { ar: "ملاحظة — مش هتظهر في الموقع", en: "Note — not on the site" };
export const REQ_LABEL: Record<string, string> = { ar: "بيظهر لما تضيف", en: "Shows once you add" };
