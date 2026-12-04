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
import { fitStockProps } from "./photofit.ts";

export const VERTICALS = ["dental", "derma", "pediatrics", "physio", "eye", "ivf", "general", "polyclinic"] as const;
export type Vertical = (typeof VERTICALS)[number];

/** Data keys a node may require. Aliases (the library's names) map to one fact. Fix round 2: `services:2`,
 * `address`, `map`; per page: `sold` (the page sells one of the clinic's services, `page.sells`), `sold_price` (that
 * service has a shown price), `consult_price` (a priced check-up / consultation); the clinic's promises
 * (`promise:<key>`, PROMISES below); and any key negated with «!» (render only while the clinic does NOT have it). */
export const FACT_KEYS = [
  "rating", "years", "treated", "cases", "reviews", "insurers", "accreditations", "payments", "instalments", "offer",
  "whatsapp", "phone", "prices", "portrait", "doctors", "doctors:2", "branches:2", "services:2", "hours", "logo", "address",
  "sold", "sold_price", "consult_price", "page_price",
  // Fix round 3: `promises:3` (three or more promises on — a promise list shows, with its heading), `equipment` (the
  // owner's own device / technology lines, `proof.equipment`), `offer_price` (the page's offer has the owner's price).
  "promises:3", "equipment", "offer_price",
] as const;
const ALIAS: Record<string, string> = { doctor_photo: "portrait", doctors2: "doctors:2", branches2: "branches:2", installments: "instalments" };
export const factKey = (k: string): string => k.startsWith("!") ? "!" + (ALIAS[k.slice(1)] ?? k.slice(1)) : ALIAS[k] ?? k;
const PROMISE_RE = /^promise:[a-z_]{2,24}$/;

// ------------------------------------------------------------------------------------------------ services the clinic sells
/**
 * Fix round 4 (CRITIQUE4 P0-2): copy that names a specific treatment («ابتسامة هوليوود», «الفينير بيعيش قد إيه؟»,
 * «زراعة», «تقويم») is true only for a clinic that sells it. `service:<tag>` is a fact when one of the clinic's services
 * (name or specialty) matches the tag; library copy that names a treatment is bound to it (`requires`, `by_fact`), with
 * a neutral line as the base. A tag also matches the words of a landing's `sells_match`: a landing whose treatment the
 * clinic does not sell is held back on publish (`heldLanding`). `SERVICE_WORDS` is the authoring audit's word list.
 */
export const SERVICE_TAGS: Record<string, RegExp> = {
  veneers: /فينير|فنير|لومينير|هوليو|veneer|lumineer|hollywood/i,
  implants: /زراع[ةه](?! ?(ال)?شعر)|زرع (ال)?(أسنان|اسنان|ضرس)|implant/i,
  hair: /زراع[ةه] ?(ال)?شعر|hair transplant/i,
  ortho: /تقويم|orthodont|braces|aligner/i,
  whitening: /تبييض|whiten/i,
  // Fix round 5 (CRITIQUE5 P0-A): hair / skin laser only — «تبييض الأسنان بالليزر» is whitening, not laser.
  laser: /^(?!.*(تبييض|أسنان|اسنان|سنان|ضرس|whiten|teeth|tooth|dental)).*(ليزر|laser)/i,
  hydrafacial: /هيدرا ?فيش|هيدرافيشل|hydra ?facial/i,
  botox: /بوتوكس|botox/i,
  filler: /فيلر|filler/i,
  physio: /علاج طبيعي|العلاج الطبيعي|physio/i,
  vaccines: /التطعيم|تطعيمات|vaccin/i,
};
export const SERVICE_TAG_KEYS = Object.keys(SERVICE_TAGS);
/** The treatment tags a text names. */
export const serviceTagsIn = (t: string): string[] => SERVICE_TAG_KEYS.filter((k) => SERVICE_TAGS[k].test(t));
const SERVICE_RE = /^service:[a-z_]{2,24}$/;
export const isFactKey = (k: unknown): boolean => {
  if (typeof k !== "string") return false;
  const x = factKey(k).replace(/^!/, "");
  return (FACT_KEYS as readonly string[]).includes(x) || PROMISE_RE.test(x) || (SERVICE_RE.test(x) && SERVICE_TAG_KEYS.includes(x.slice(8)));
};
/** Whether the facts meet one key (`!key` = the fact is absent). */
export const factMet = (facts: Set<string>, k: string): boolean => {
  const f = factKey(k);
  return f.startsWith("!") ? !facts.has(f.slice(1)) : facts.has(f);
};

// ------------------------------------------------------------------------------------------------ the clinic's promises
/**
 * «وعود العيادة» (fix round 2, critique P0-2): operational facts the owner switches on in «بيانات الثقة»
 * (`proof.promises`, plus their own lines in `proof.promises_custom`). Template claim lists render only the promises the
 * clinic switched on (`requires: "promise:<key>"` on the item); none on → the list renders nothing (its section
 * collapses). `v` lists the verticals the editor suggests the promise for (null = every vertical).
 */
export interface PromiseDef { key: string; label: I18n; v: string[] | null; by?: Record<string, I18n> }
export const PROMISES: PromiseDef[] = [
  { key: "sterile", label: { ar: "أدوات معقّمة ومغلّفة لكل مريض", en: "Sterilised, sealed instruments for every patient" }, v: ["dental", "derma", "general", "polyclinic", "eye", "ivf"] },
  { key: "same_doctor", label: { ar: "نفس الدكتور من الكشف للمتابعة", en: "The same doctor from check-up to follow-up" }, v: null },
  { key: "records", label: { ar: "ملفك الطبي محفوظ عندنا", en: "Your medical file is kept on record" }, v: null,
    by: { dental: { ar: "أشعتك وصورك محفوظة في ملفك", en: "Your X-rays and photos are kept in your file" } } },
  { key: "written_plan", label: { ar: "خطة وسعر مكتوبين قبل العلاج", en: "A written plan and price before treatment" }, v: null },
  { key: "price_before", label: { ar: "السعر بيتقال قبل أي خطوة", en: "The price is said before any step" }, v: null },
  { key: "unhurried", label: { ar: "وقت كافي لكل كشف، من غير استعجال", en: "Unhurried time for every check-up" }, v: null },
  { key: "limited_daily", label: { ar: "عدد محدود من المرضى في اليوم", en: "A limited number of patients a day" }, v: null },
  { key: "on_time", label: { ar: "بنلتزم بميعادك", en: "We keep to your appointment time" }, v: null },
  { key: "confirm_call", label: { ar: "الاستقبال بيأكد كل ميعاد", en: "Reception confirms every appointment" }, v: null },
  { key: "follow_up", label: { ar: "متابعة بعد الزيارة", en: "Follow-up after the visit" }, v: null },
  { key: "receipt", label: { ar: "إيصال لكل زيارة", en: "A receipt for every visit" }, v: null },
  { key: "patch_test", label: { ar: "تجربة على جزء صغير قبل أول جلسة ليزر", en: "A patch test before the first laser session" }, v: ["derma"] },
  { key: "female_staff", label: { ar: "طبيبة أو أخصائية ستات متاحة", en: "A female doctor or specialist available" }, v: ["derma", "dental", "general", "polyclinic", "physio"] },
  { key: "kids_space", label: { ar: "مكان انتظار مريح للأطفال", en: "A child-friendly waiting area" }, v: ["pediatrics", "dental", "general", "polyclinic"] },
  { key: "vaccine_reminder", label: { ar: "تذكير بمواعيد التطعيم", en: "Vaccine reminders" }, v: ["pediatrics", "general", "polyclinic"] },
  { key: "home_plan", label: { ar: "تمارين للبيت بعد كل جلسة", en: "Home exercises after every session" }, v: ["physio"] },
  // Fix round 3 (CRITIQUE3 P0-2): the common honest promises the library used to state without data.
  { key: "waiting_area", label: { ar: "مكان انتظار هادي ونضيف", en: "A calm, clean waiting area" }, v: null },
  { key: "explained", label: { ar: "كل علاج بيتشرحلك قبل ما يبدأ", en: "Every treatment is explained before it starts" }, v: null },
  { key: "agreed_price", label: { ar: "السعر اللي اتفقنا عليه هو اللي هتدفعه", en: "The price we agree is the price you pay" }, v: null },
  { key: "followup_whatsapp", label: { ar: "متابعة بعد العلاج على واتساب", en: "Follow-up after treatment on WhatsApp" }, v: null },
  { key: "doctor_sees", label: { ar: "الدكتور بيكشف عليك بنفسه", en: "The doctor examines you in person" }, v: null },
  { key: "same_day_confirm", label: { ar: "بنأكد ميعادك في نفس اليوم", en: "We confirm your booking the same day" }, v: null },
  { key: "free_followup", label: { ar: "زيارة متابعة مجانية خلال أسبوعين لنفس الشكوى", en: "A free follow-up within two weeks for the same complaint" }, v: ["general", "polyclinic", "pediatrics"] },
  { key: "smile_design", label: { ar: "تصميم ابتسامة رقمي توافق عليه قبل أي تحضير", en: "A digital smile design you approve before any preparation" }, v: ["dental"] },
  { key: "one_file", label: { ar: "ملف طبي واحد بين كل التخصصات", en: "One medical file across every specialty" }, v: ["polyclinic", "general"] },
];
export const PROMISE_KEYS = PROMISES.map((x) => x.key);
/** A promise's line for the clinic's vertical. */
export const promiseLabel = (key: string, vertical: string): I18n | null => {
  const d = PROMISES.find((x) => x.key === key);
  return d ? d.by?.[vertical] ?? d.label : null;
};

/** The owner's own device / technology lines (`proof.equipment`: up to 4 i18n texts, «جهاز ليزر ديود بتبريد»). */
export function equipmentOf(data: SiteData): I18n[] {
  const p = isObj(data.proof) ? data.proof as Obj : {};
  return (Array.isArray(p.equipment) ? p.equipment : []).filter((x): x is I18n => isObj(x) && !!textOf(x).trim()).slice(0, 4);
}

/** What each fact is, for the editor («بيظهر لما تضيف …») and the pre-publish list. */
export const FACT_LABEL: Record<string, I18n> = {
  rating: { ar: "تقييم العيادة (بيانات الثقة)", en: "the clinic's rating (trust data)" },
  "services:2": { ar: "خدمتين أو أكتر", en: "two services or more" },
  address: { ar: "عنوان فرع", en: "a branch address" },
  sold: { ar: "الخدمة اللي الصفحة بتبيعها (إعدادات الصفحة)", en: "the service this page sells (page settings)" },
  sold_price: { ar: "سعر الخدمة اللي الصفحة بتبيعها", en: "a price for the service this page sells" },
  consult_price: { ar: "سعر الكشف", en: "a check-up price" },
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
  "promises:3": { ar: "3 وعود أو أكتر في وعود العيادة (بيانات الثقة)", en: "three or more of the clinic's promises (trust data)" },
  equipment: { ar: "أجهزة العيادة (بيانات الثقة)", en: "the clinic's equipment (trust data)" },
  offer_price: { ar: "سعر العرض بتاعك (ده عرضي)", en: "your own offer price (this is my offer)" },
  page_price: { ar: "سعر ظاهر في الصفحة دي", en: "a price shown on this page" },
  own_photo: { ar: "صورة العيادة نفسها مكان الصورة الجاهزة", en: "the clinic's own photo in place of the starter photo" },
};

/** The label of any requires key (promises and negations included). */
export function factLabel(k: string, lang: string): string {
  const l = lang === "ar" ? "ar" : "en";
  const f = factKey(k);
  if (f.startsWith("!")) return (l === "ar" ? "مش " : "no ") + factLabel(f.slice(1), lang);
  if (f.startsWith("service:")) {
    const t = SERVICE_LABEL[f.slice(8)];
    return l === "ar" ? `خدمة ${t?.ar ?? f.slice(8)} في خدمات العيادة` : `a ${t?.en ?? f.slice(8)} service in the clinic's services`;
  }
  if (f.startsWith("promise:")) {
    const d = PROMISES.find((x) => x.key === f.slice(8));
    const name = d ? d.label[l] : f.slice(8);
    return l === "ar" ? `«${name}» في وعود العيادة (بيانات الثقة)` : `“${name}” in the clinic's promises (trust data)`;
  }
  return FACT_LABEL[f]?.[l] ?? f;
}

const SERVICE_LABEL: Record<string, I18n> = {
  veneers: { ar: "فينير / ابتسامة هوليوود", en: "veneers / Hollywood smile" }, implants: { ar: "زراعة أسنان", en: "dental implants" },
  hair: { ar: "زراعة شعر", en: "hair transplant" }, ortho: { ar: "تقويم", en: "orthodontics" }, whitening: { ar: "تبييض", en: "whitening" },
  laser: { ar: "ليزر", en: "laser" }, hydrafacial: { ar: "هيدرافيشال", en: "HydraFacial" }, botox: { ar: "بوتوكس", en: "Botox" },
  filler: { ar: "فيلر", en: "filler" }, physio: { ar: "علاج طبيعي", en: "physiotherapy" }, vaccines: { ar: "تطعيمات", en: "vaccines" },
};

/** A landing's specialty when it names no treatment tag (the held-page note). */
const VERTICAL_LABEL: Record<string, I18n> = {
  dental: { ar: "خدمات أسنان", en: "dental services" }, derma: { ar: "خدمات جلدية وبشرة", en: "skin services" },
  pediatrics: { ar: "كشف أطفال", en: "children's check-ups" }, physio: { ar: "علاج طبيعي", en: "physiotherapy" },
  eye: { ar: "خدمات عيون", en: "eye services" }, ivf: { ar: "خدمات الخصوبة", en: "fertility services" },
  general: { ar: "كشف باطنة / طب أسرة", en: "internal / family medicine" }, polyclinic: { ar: "الخدمة دي", en: "this service" },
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
  // Fix round 4 (CRITIQUE4 P1-10): internal / family medicine votes too, so a clinic of children's, physio and
  // internal-medicine doctors reads as the polyclinic it is (neutral family copy), not as a children's clinic.
  ["general", /باطن|طب (ال)?أسر[ةه]|سكر|ضغط|internal medicine|internist|family medicine|general practi|diabetes/i],
];
const voteOf = (s: string): Vertical | null => {
  for (const [v, re] of WORDS) if (re.test(s)) return v;
  return null;
};

/** Fix round 5 (CRITIQUE5 P0-A): the vertical a short owner text names (a proof label «ابتسامة رجعت» is dental), or
 * null. A landing shows a proof item only when it names no other vertical than the page's own. */
export const textVertical = (s: string): Vertical | null => voteOf(s) ?? (/ابتسام|smile/i.test(s) ? "dental" : null);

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

/** The vertical of a list of doctors / services for copy over it: the clinic's own while every item whose words name
 * a vertical names that one, else «polyclinic» (neutral family copy). */
export function listVertical(items: { name?: unknown; specialty?: unknown; title?: unknown }[], mine: Vertical): Vertical {
  const vs = new Set(items.map((x) => voteOf(`${textOf(x.specialty)} ${textOf(x.title)} ${textOf(x.name)}`)).filter((v): v is Vertical => !!v));
  if (!vs.size || (vs.size === 1 && vs.has(mine))) return mine;
  if (mine === "general" && [...vs].every((v) => v === "general" || v === "pediatrics")) return mine;
  return "polyclinic";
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
  if ((data.services ?? []).length >= 2) f.add("services:2");
  if ((data.branches ?? []).some((b) => textOf(b.address).trim())) f.add("address");
  if (consultService(data)) f.add("consult_price");
  for (const x of data.services ?? []) for (const t of serviceTagsIn(`${textOf(x.name)} ${textOf(x.specialty)}`)) f.add("service:" + t);
  for (const k of Array.isArray(p.promises) ? p.promises : []) if (typeof k === "string" && PROMISE_KEYS.includes(k)) f.add("promise:" + k);
  if (Array.isArray(p.promises_custom) && p.promises_custom.some((x) => textOf(x).trim())) f.add("promise:custom");
  const nPromises = (Array.isArray(p.promises) ? p.promises.filter((k) => typeof k === "string" && PROMISE_KEYS.includes(k)).length : 0) +
    (Array.isArray(p.promises_custom) ? p.promises_custom.filter((x) => textOf(x).trim()).length : 0);
  if (nPromises >= 3) f.add("promises:3");
  if (equipmentOf(data).length) f.add("equipment");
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

// ------------------------------------------------------------------------------------------------ what a page sells
type Svc = SiteData["services"][number];
const shownPrice = (data: SiteData, s: Svc | undefined | null) => !!data.show_prices && !!s && typeof s.price === "number" && s.price > 0;
/** The clinic's check-up / consultation service with a shown price (the «الكشف 400 ج.م» line). */
export function consultService(data: SiteData): Svc | null {
  return (data.services ?? []).find((x) => shownPrice(data, x) && /كشف|استشار|consult|check-?up|visit/i.test(textOf(x.name))) ?? null;
}
/** The page settings: `sells_service` (the owner's pick, an id), `sells_match` (the template's keywords, a regex source),
 * `sells_vertical` (the template's own vertical: a dental landing never sells a derma check-up) and `sells_bundle` (the
 * landing sells a bundle — exam + X-ray + cleaning — priced only by the owner's own offer price, never by one service). */
export interface Sells { sells_service?: string; sells_match?: string; sells_vertical?: string; sells_bundle?: boolean }
/** A service's vertical by its own words (null: no vertical words, e.g. «كشف»). */
export const serviceVertical = (x: Svc): Vertical | null => voteOf(`${textOf(x.name)} ${textOf(x.specialty)}`);
/** Whether a landing of vertical `land` fits a clinic of vertical `clinic`. */
export function landingFits(land: unknown, clinic: Vertical): boolean {
  if (typeof land !== "string" || !land) return true;
  if (land === clinic || clinic === "polyclinic") return true;
  if (land === "general") return clinic === "general" || clinic === "pediatrics";
  return clinic === "general" && land === "pediatrics";
}
/**
 * The services of the landing's own kind (fix round 4, CRITIQUE4 P0-4): a service of the landing's own vertical by its
 * words, or a plain one («كشف», no vertical words) only on a clinic of that same vertical. On a mixed clinic a plain
 * «كشف باطنة» is not a physio service: the physio landing never borrows it.
 */
export function kinServices(data: SiteData, sells: unknown, vertical?: Vertical): Svc[] {
  const land = isObj(sells) && typeof sells.sells_vertical === "string" ? sells.sells_vertical : null;
  if (!land) return data.services ?? [];
  const mine = vertical ?? clinicVertical(data);
  const same = (v: Vertical | null) => v === land || (land === "general" && v === "polyclinic");
  return (data.services ?? []).filter((x) => {
    const v = serviceVertical(x);
    return v ? same(v) : mine === land || (land === "general" && (mine === "general" || mine === "polyclinic"));
  });
}
/**
 * The clinic service a landing page sells (fix round 3, CRITIQUE3 P0-3; fix round 4, CRITIQUE4 P0-4): the owner's
 * pick, else the first service whose name matches the template's keywords — one of the landing's own vertical first
 * (a physio assessment on a family clinic is sold even though the clinic is «general»), else a plain service on a
 * clinic of a fitting vertical; a priced one first. Never a fallback to «any check-up». Null → the landing uses its
 * price-free variant and the editor asks the owner to pick the service.
 */
export function soldService(data: SiteData, sells: unknown, vertical?: Vertical): Svc | null {
  if (!isObj(sells)) return null;
  const list = data.services ?? [];
  if (typeof sells.sells_service === "string") {
    const own = list.find((x) => x.id === sells.sells_service);
    if (own) return own;
  }
  if (typeof sells.sells_match !== "string" || !sells.sells_match) return null;
  let re: RegExp;
  try {
    re = new RegExp(sells.sells_match, "i");
  } catch {
    return null;
  }
  const mine = vertical ?? clinicVertical(data);
  const land = typeof sells.sells_vertical === "string" ? sells.sells_vertical : null;
  const hits = list.filter((x) => re.test(textOf(x.name)));
  const own = land ? hits.filter((x) => serviceVertical(x) === land) : [];
  const pool = own.length ? own : landingFits(land, mine) ? kinServices(data, sells, mine).filter((x) => hits.includes(x)) : [];
  return pool.find((x) => shownPrice(data, x)) ?? pool[0] ?? null;
}
/**
 * Fix round 4 (CRITIQUE4 P0-2), fix round 5 (CRITIQUE5 P0-A): a landing that sells a service is held back unless the
 * clinic sells it — ONE definition, `soldService`: a service of the landing's own vertical whose name matches the
 * landing's own keywords (`sells_match`), or the owner's pick. The published site leaves a held page out (render.ts),
 * the pre-publish panel says why and the page picker lists it as unavailable (a warning: the rest of the site
 * publishes, the owner may still add and edit the page). Returns what the page would present as offered (its treatment
 * tags, else `v:<its vertical>`), or null: the page may publish.
 */
export function heldLanding(data: SiteData, page: unknown, vertical?: Vertical): string[] | null {
  if (!isObj(page) || typeof page.sells_match !== "string" || !page.sells_match) return null;
  if (soldService(data, page, vertical)) return null;
  const tags = serviceTagsIn(page.sells_match);
  return tags.length ? tags : ["v:" + (typeof page.sells_vertical === "string" ? page.sells_vertical : "general")];
}
/**
 * Fix round 5 (CRITIQUE5 P0-B): the doctors a service page may feature on its own — those whose specialty / title names
 * the page's vertical (a landing's `sells_vertical`), or name none on a clinic of that vertical. A page that sells
 * nothing features any doctor (null: no filter). Empty → a single-doctor feature («دكتورك») is left out on that page.
 */
export function pageDoctors<D extends { specialty?: unknown; title?: unknown }>(data: SiteData, page: unknown, doctors: D[], vertical?: Vertical): D[] | null {
  const land = isObj(page) && typeof page.sells_vertical === "string" && page.sells_vertical ? page.sells_vertical : null;
  if (!land) return null;
  const mine = vertical ?? clinicVertical(data);
  return doctors.filter((d) => {
    const v = textVertical(`${textOf(d.specialty)} ${textOf(d.title)}`);
    return v ? v === land || (land === "general" && v === "polyclinic") : mine === land;
  });
}
/** A treatment tag's name (for the pre-publish panel). */
export const serviceLabel = (tag: string, lang: string): string =>
  (tag.startsWith("v:") ? VERTICAL_LABEL[tag.slice(2)] : SERVICE_LABEL[tag])?.[lang === "ar" ? "ar" : "en"] ?? tag;
/** The owner's own offer price on a page (an offer they confirmed: a typed price, not the template's example). */
function ownOfferPrice(n: unknown): boolean {
  if (!isObj(n)) return false;
  const p = isObj(n.props) ? n.props as Obj : {};
  if (n.type === "offer" && p.example !== true && p.offer_example !== true && typeof p.price === "number" && p.price > 0) return true;
  return (Array.isArray(n.children) ? n.children : []).some(ownOfferPrice);
}
const hasType = (n: unknown, type: string): boolean =>
  isObj(n) && (n.type === type || (Array.isArray(n.children) && n.children.some((c) => hasType(c, type))));
/** The per-page facts of a page that sells a service. A bundle page has `sold_price` only with the owner's offer price. */
export function pageFacts(data: SiteData, sells: unknown, site: Set<string>, sections?: unknown[], vertical?: Vertical): { facts: Set<string>; sold: Svc | null; bundle: boolean } {
  const bundle = isObj(sells) && sells.sells_bundle === true;
  const offer = (sections ?? []).some(ownOfferPrice);
  const sold = soldService(data, sells, vertical);
  // Fix round 4 (CRITIQUE4 P1-11): `page_price` — this page itself shows a price (a landing's own price or offer, or a
  // page that lists the services with the clinic's prices), so «a clear price» lines bind to the page, not the site.
  const selling = isObj(sells) && (!!sells.sells_match || !!sells.sells_service || sells.sells_bundle === true);
  const lists = !selling && site.has("prices") && (sections ?? []).some((x) => hasType(x, "services"));
  if (!sold && !offer && !lists) return { facts: site, sold: null, bundle };
  const f = new Set(site);
  if (offer) f.add("offer_price");
  if (sold) {
    f.add("sold");
    if (bundle ? offer : shownPrice(data, sold)) f.add("sold_price");
  }
  if (offer || f.has("sold_price") || lists) f.add("page_price");
  return { facts: f, sold, bundle };
}

// ------------------------------------------------------------------------------------------------ the pre-pass
export type ExampleMode = "hide" | "badge" | "plain";
export interface Honesty {
  /** hide: the published page; badge: the editor and its preview; plain: thumbnails (examples shown, no badge). */
  examples: ExampleMode;
  vertical: Vertical;
  facts: Set<string>;
  /** Set while inside a section (without an h1) that shows a starter photo: its ownership captions do not publish. */
  stockSec?: boolean;
  /** Fix round 4 (P1-6): the theme (starter photos are fitted per theme) and whether the section is a hero (an h1). */
  theme?: string;
  hero?: boolean;
  /** The page's own vertical for its photos (a landing's `sells_vertical`), else the clinic's. */
  pv?: string;
  /** Fix round 4 (CRITIQUE4 P1-10): the vertical copy of a section that lists the doctors / the services follows what
   * is listed — the clinic's vertical when every listed one shares it, else the neutral family copy («polyclinic»). */
  docV?: Vertical;
  svcV?: Vertical;
  /** Starter photos already placed on the page (a fitted swap never repeats one). */
  used?: Set<string>;
  /** Fix round 6: starter photos the page shows natively (a swap never takes one) and the home page's photos (a site
   * page steps away from them when another fitting photo exists). */
  reserve?: Set<string>;
  soft?: Set<string>;
}

/**
 * Fix round 4 (CRITIQUE4 P0-3): licensed starter photos may set a mood (hero, atmosphere, care moment) but are never
 * captioned or framed as THIS clinic, its branch, its team or a doctor. A short caption / eyebrow / sub-line that names
 * the clinic, a branch or the team («العيادة · {branch}», «العيادة والفريق، زي ما هم», "The studio · {branch}") in a
 * section that shows a starter photo — or an image's own caption over a starter photo — is left out on publish (badged
 * «بيظهر لما تحط صورة العيادة» in the editor) until the clinic's own upload replaces the photo. Heroes (an h1) keep
 * their «{clinic} · {branch}» label: it names the page, not the picture.
 */
export const OWN_CLAIM = /\{branch\}|\{clinic\}|(^|[\s·،,(])(ال)?(عيادة|عيادتنا|العياده|الفريق|فريقنا|فرع|فروعنا|مكانّا|مكاننا)(?=$|[\s·،,.)])|\b(the|our) (clinic|team|studio|branch|centre|center)\b|\bstudio\b/i;
const OWN_MAX = 60;
const isStarter = (p: Obj) => isObj(p.stock) && !(typeof p.src === "string" && p.src);
/** Whether a section shows a starter photo (any image whose resolved props hold only a stock reference). */
function hasStarter(n: Node, mine: Vertical): boolean {
  const pr = n.props ? propsFor(n.props as Obj, mine) : {};
  if (n.type === "image" && isStarter(pr)) return true;
  return (n.children ?? []).some((c) => hasStarter(c, mine));
}
const has = (n: Node, type: string): boolean => n.type === type || (n.children ?? []).some((c) => has(c, type));
const hasH1 = (n: Node): boolean => (n.type === "heading" && (n.props as Obj | undefined)?.level === "h1") || (n.children ?? []).some(hasH1);
/** A caption-like text that claims a picture is the clinic's own. */
export function ownClaim(v: unknown): boolean {
  if (!isObj(v)) return false;
  return Object.values(v).some((t) => typeof t === "string" && t.trim().length <= OWN_MAX && OWN_CLAIM.test(t));
}

export const requiresOf = (v: unknown): string[] => (typeof v === "string" ? [v] : Array.isArray(v) ? v.filter((x): x is string => typeof x === "string") : []).map(factKey);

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

/** The props of a node for this clinic: `by_vertical` merged, then `by_fact` (the first condition the clinic's facts
 * meet, in order: `{ "sold_price": {...}, "!doctors:2": {...} }`), text variants resolved. */
export function propsFor(props: Obj, mine: Vertical, facts?: Set<string>): Obj {
  let p = props;
  if (isObj(p.by_vertical)) {
    const bv = p.by_vertical as Obj;
    const over = bv[mine] ?? (mine === "polyclinic" ? bv.general : undefined) ?? bv.other;
    const { by_vertical: _bv, ...rest } = p;
    p = isObj(over) ? { ...rest, ...over } : rest;
  }
  if (isObj(p.by_fact)) {
    const bf = p.by_fact as Obj;
    const { by_fact: _bf, ...rest } = p;
    p = rest;
    if (facts) {
      for (const [cond, over] of Object.entries(bf)) {
        if (isObj(over) && cond.split("+").every((k) => factMet(facts, k))) {
          p = { ...p, ...over };
          break;
        }
      }
    }
  }
  return resolveTexts(p, mine) as Obj;
}

/** The offer fields an owner fills (a landing's offer): published only once the owner confirmed them as theirs. */
export const OFFER_FIELDS = ["price", "old_price", "until", "installments", "sticker", "countdown"] as const;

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
  /** An offer whose numbers are the template's example (editor: badged, with «ده عرضي»). */
  __exo?: true;
}

const CONTAINER = new Set(["section", "row", "column"]);

/** One node for this render, or null when it does not render here. `lost` is set when publish drops content. */
function prep(n: Node, h: Honesty, lost: { v: boolean }): Node | null {
  const raw = (n.props ?? {}) as Obj;
  if (!verticalOk(raw.vertical, h.vertical)) return null;
  let props: Obj & Marks = { ...propsFor(raw, h.vertical, h.facts) };
  // Fix round 4 (CRITIQUE4 P1-6): a starter photo that does not fit the clinic (vertical, audience, a face in a hero,
  // retired) is swapped for a fitting people-free one, else the slot's plate (photofit.ts).
  if (isObj(props.stock)) props = fitStockProps(props, { vertical: h.pv ?? h.vertical, hero: !!h.hero, theme: h.theme, avoid: h.used, reserve: h.reserve, soft: h.soft }) as Obj & Marks;
  if (isObj(props.stock) && typeof (props.stock as Obj).id === "string") h.used?.add((props.stock as Obj).id as string);
  delete props.vertical;
  const hide = h.examples === "hide";
  const missing = requiresOf(props.requires).filter((k) => !factMet(h.facts, k));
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
  // Fix round 4 (CRITIQUE4 P0-3): no ownership caption beside / on a starter photo.
  if (h.stockSec && (n.type === "eyebrow" || n.type === "text") && ownClaim(props.text)) missing.push("own_photo");
  if (n.type === "image" && isStarter(props) && ownClaim(props.caption)) {
    if (hide || h.examples === "plain") delete props.caption;
  }
  if (missing.length) {
    if (hide || h.examples === "plain") {
      lost.v = true;
      return null;
    }
    props.__req = missing;
  }
  // An offer whose numbers are the template's (a landing's example offer): the numbers go on publish, the offer stays
  // (its price then comes from the clinic's own service); the editor badges them and offers «ده عرضي».
  if (props.offer_example === true) {
    if (hide || h.examples === "plain") {
      if (hide) for (const k of OFFER_FIELDS) delete props[k];
    } else props.__exo = true;
  }
  delete props.offer_example;
  // A slot for the clinic's own photo only (`own`): its starter photo is a stand-in that never publishes.
  if (n.type === "image" && props.own === true && hide && !(typeof props.src === "string" && props.src)) delete props.stock;
  // List items bound to clinic data (`requires`, promises) or to verticals.
  for (const [k, v] of Object.entries(props)) {
    if (!Array.isArray(v) || !v.some((it) => isObj(it) && (it.requires !== undefined || it.vertical !== undefined))) continue;
    const out: unknown[] = [];
    for (const it of v) {
      if (!isObj(it) || (it.requires === undefined && it.vertical === undefined)) { out.push(it); continue; }
      const { requires: rq, vertical: vt, ...rest } = it;
      if (!verticalOk(vt, h.vertical)) continue;
      const miss = requiresOf(rq).filter((x) => !factMet(h.facts, x));
      // `__pk`: the promises an item stands for (a promises list does not repeat them).
      const pk = requiresOf(rq).filter((x) => x.startsWith("promise:")).map((x) => x.slice(8));
      const kept = pk.length ? { ...rest, __pk: pk } : rest;
      if (!miss.length) out.push(kept);
      else if (hide || h.examples === "plain") lost.v = true;
      else out.push({ ...kept, __req: miss });
    }
    props[k] = out;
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
      const h1 = hasH1(n);
      const lists = has(n, "doctors") || has(n, "doctor") ? h.docV : has(n, "services") ? h.svcV : undefined;
      const hs = { ...h, hero: h1, ...(!h1 && hasStarter(n, h.vertical) ? { stockSec: true } : {}), ...(lists && !h1 ? { vertical: lists } : {}) };
      const kids = n.children.map((c) => prep(c, hs, inner)).filter((c): c is Node => !!c);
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

/** Every starter-photo id in a draft (or any part of one). */
export function stockIds(n: unknown, out = new Set<string>()): Set<string> {
  if (Array.isArray(n)) for (const x of n) stockIds(x, out);
  else if (isObj(n)) {
    if (isObj(n.stock) && typeof n.stock.id === "string") out.add(n.stock.id);
    for (const v of Object.values(n)) if (v && typeof v === "object") stockIds(v, out);
  }
  return out;
}

/** A page draft for this render (header and footer included). */
export function prepDraft(d: PageDraftV2, h0: Honesty): PageDraftV2 {
  const lost = { v: false };
  const h: Honesty = { ...h0, used: new Set(h0.used ?? []), reserve: stockIds([d.sections, d.header, d.footer]) };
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
