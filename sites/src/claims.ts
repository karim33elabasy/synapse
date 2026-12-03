// Claim lint (fix round 2, critique P0-2): a deny-list of claim phrases (Arabic and English), each bound to the fact
// that backs it. A published page that says «واتساب» without a WhatsApp number, «معقّمة» without the clinic's «أدوات
// معقّمة» promise, «بموافقة أصحابها» without reviews… makes a promise the clinic never made. Used by the unit test
// (every template and landing with a facts-empty clinic) and by the editor's pre-publish check.

import { draftLines } from "./draftlines.ts";
import type { SiteData } from "./types.ts";
import { factLabel, factMet, siteFacts } from "./honesty.ts";
import { CONSENTS } from "./i18n.ts";

/** The form's consent line (stored with each request, SEC-023) asks leave to contact by phone or WhatsApp; it is the
 * visitor's consent, not a claim of the clinic, and is left out. */
const unconsent = (t: string): string => Object.values(CONSENTS).flatMap((c) => Object.values(c)).reduce((x, c) => x.split(c).join(" "), t);

export interface ClaimRule { re: RegExp; fact: string; what: string }
/** Each phrase and the fact (honesty.ts FACT_KEYS or `promise:<key>`) that must be true for it to be said. */
export const CLAIM_RULES: ClaimRule[] = [
  { re: /واتساب|وتساب|whats\s?app/i, fact: "whatsapp", what: "WhatsApp" },
  { re: /الخريطة|خرايط|خرائط جوجل|google maps|on the map|directions/i, fact: "address", what: "map" },
  { re: /تأمين|التأمينات|insurance|insurer/i, fact: "insurers", what: "insurance" },
  { re: /★|[0-9٠-٩][.,٫][0-9٠-٩]\s*\/\s*[5٥]|تقييم\s*[0-9٠-٩]|rated\s*[0-9]/i, fact: "rating", what: "rating" },
  { re: /بموافق[ةت]|with (?:their )?consent|published with consent/i, fact: "reviews", what: "reviews consent" },
  { re: /سن(?:ة|ين|وات) خبرة|years of experience|منذ\s*[0-9٠-٩]{4}|since\s*[0-9]{4}/i, fact: "years", what: "years" },
  { re: /تقسيط|قسّط|بالتقسيط|instal(?:l)?ment|valU|InstaPay|إنستاباي/i, fact: "instalments", what: "instalments" },
  { re: /لفترة محدودة|لمدة محدودة|العرض ينتهي|limited[- ]time|offer ends/i, fact: "offer", what: "limited offer" },
  { re: /بسعر واضح|السعر واضح|أسعار واضحة|clear price|transparent pric/i, fact: "prices", what: "clear prices" },
  { re: /[0-9٠-٩][0-9٠-٩,٬]*\s*(?:ج\.?\s?م|جنيه)|EGP\s*[0-9]|[0-9]\s*EGP/, fact: "prices", what: "a price" },
  { re: /معقّم|معقم|مغلّف|sterili[sz]|single-use/i, fact: "promise:sterile", what: "sterile instruments" },
  { re: /نفس الدكتور|نفس الطبيب|نفس الدكتورة|same doctor/i, fact: "promise:same_doctor", what: "same doctor" },
  { re: /عدد محدود|limited number/i, fact: "promise:limited_daily", what: "limited patients a day" },
  { re: /بنلتزم بميعاد|في ميعادك بالظبط|بالدقيقة|on time\b|punctual/i, fact: "promise:on_time", what: "on time" },
  { re: /خطة مكتوبة|مكتوبة قبل|مكتوبين قبل|in writing|written plan|written price/i, fact: "promise:written_plan", what: "written plan" },
  { re: /بياخد وقته|بتاخد وقتها|من غير استعجال|unhurried|takes (?:his|her|their) time|takes time with/i, fact: "promise:unhurried", what: "unhurried" },
  { re: /إيصال|receipt/i, fact: "promise:receipt", what: "receipt" },
  { re: /تجربة على جزء|اختبار حساسية|اختبار صغير|تجربة صغيرة|patch test/i, fact: "promise:patch_test", what: "patch test" },
];

/** Promise rules may also be met by a related promise (a written plan ≈ the price said before). */
const ALSO: Record<string, string[]> = { "promise:written_plan": ["promise:price_before"], "promise:on_time": ["promise:confirm_call"] };

/** The claims in `text` that the clinic's facts do not back: «what — the phrase». */
export function claimLint(raw: string, data: SiteData, facts?: Set<string>): string[] {
  const f = facts ?? siteFacts(data, []);
  const text = unconsent(raw);
  const out: string[] = [];
  for (const r of CLAIM_RULES) {
    if (factMet(f, r.fact) || (ALSO[r.fact] ?? []).some((k) => factMet(f, k))) continue;
    const m = text.match(r.re);
    if (m) out.push(`${r.what}: «${text.slice(Math.max(0, m.index! - 25), m.index! + m[0].length + 25).trim()}»`);
  }
  return out;
}

/** For the editor's pre-publish list: each unbacked claim with what would back it. */
export function claimsToFix(raw: string, data: SiteData, lang = "ar", facts?: Set<string>): { phrase: string; needs: string }[] {
  const f = facts ?? siteFacts(data, []);
  const text = unconsent(raw);
  const out: { phrase: string; needs: string }[] = [];
  for (const r of CLAIM_RULES) {
    if (factMet(f, r.fact) || (ALSO[r.fact] ?? []).some((k) => factMet(f, k))) continue;
    const m = text.match(r.re);
    if (m) out.push({ phrase: text.slice(Math.max(0, m.index! - 25), m.index! + m[0].length + 25).trim(), needs: factLabel(r.fact, lang) });
  }
  return out;
}

// ------------------------------------------------------------------------------------------------ authoring audit
/**
 * Fix round 3 (CRITIQUE3 P0-2, «stop matching by text»): the broad claim patterns. A library line (any text, heading,
 * list / steps / FAQ item, footer line, landing copy) that matches one of these states a fact about the clinic —
 * a guarantee, a device or technology, a staff attribute, a duration, «every patient / always / without exception»,
 * sterilisation, records, a pricing promise, speed, the waiting area, follow-up, the doctor's own words. It must carry
 * an EXPLICIT binding (`requires` a fact or promise, `example`, a `by_fact` condition) or be on the reviewed allow-list
 * (REVIEWED_NEUTRAL) as neutral value copy. Enforced by test/fix3.test.ts over every design, template and landing.
 */
export const CLAIM_PATTERNS: { what: string; re: RegExp }[] = [
  { what: "guarantee", re: /ضمان|بنضمن|نضمن|مضمون|guarantee/i },
  { what: "device / technology", re: /جهاز|أجهزة|اجهزة|ديود|ألكسندرايت|بانوراما|بانورامي|رقمي|رقمية|ديجيتال|ثلاثي الأبعاد|\b3D\b|CBCT|سكانر|ميكروسكوب|مجهر|ألماني|سويسري|تقنية|تكنولوجيا|أحدث|\bdevice|machine|diode|alexandrite|panoram|digital|scanner|microscope|technolog|latest\b|state-of-the-art|cutting-edge/i },
  { what: "staff attribute", re: /أخصائية|أخصائيه|طبيبة|دكتورة|ستات|سيدات|\bfemale|woman doctor|women doctors|board-certified|بورد|زمالة|معتمد|معتمدة|accredited/i },
  { what: "duration", re: /جلسة واحدة|جلسة وحدة|زيارة واحدة|في جلسة(?![\u0600-\u06FF])|نفس اليوم|في يوم واحد|في يوم(?![\u0600-\u06FF])|دقيقة|دقايق|دقائق|\d+\s*(ساعة|ساعات|يوم|أيام|أسبوع|أسابيع|شهور)|أسبوعين|خلال\s|one session|single session|in a session|one visit|single visit|same[- ]day|in a day|\bminutes?\b|\bwithin\b|\d+\s*(hours?|days?|weeks?|months?)|two weeks/i },
  { what: "every patient / always", re: /كل مريض|لكل مريض|مع كل مريض|كل زيارة|كل جلسة|كل علاج|كل حالة|دايمًا|دايما|دائمًا|دائما|أبدًا|أبدا|عمرنا ما|استثناء|every patient|each patient|every visit|every session|every treatment|every case|\balways\b|\bnever\b|without exception|no exceptions/i },
  { what: "sterilisation / hygiene", re: /معقم|معقّم|تعقيم|بتتعقم|مغلّف|مغلف|(?<!ت)نضيف|(?<!ت)نظيف|نضافة|نظافة|sterili|single-use|hygien|\bclean\b(?! ?(?:and|&) polish)|spotless/i },
  { what: "records", re: /ملف|محفوظ|بنحفظ|سجل طبي|\brecords?\b|on file|kept in your/i },
  { what: "pricing promise", re: /اتفقنا|نفس السعر|مفاجآت|مفاجأة|مفاجآة|رسوم خفية|مخفية|سعر واضح|أسعار واضحة|السعر واضح|مكتوب|بالكتابة|بيتكتب|بتتكتب|تتكتب|بنكتب|إيصال|فاتورة|من غير زيادة|no surprises|hidden (?:fee|cost)|fixed price|written|in writing|receipt|what you pay|price you agreed|no extra/i },
  { what: "speed", re: /أسرع|الأسرع|سريع|بسرعة|فورًا|فورا|في الحال(?!ات)|من غير انتظار|بدون انتظار|مفيش انتظار|fastest|faster|\bquick|instant|immediately|right away|no wait/i },
  { what: "waiting area / reception", re: /انتظار|استقبال|waiting|reception/i },
  { what: "follow-up", re: /متابعة|بنتابع|بيتابع|هنتابع|بنطمن|بنكلمك|follow[- ]?s? ?up|follows up|check (?:in|on) you|we call you after/i },
  { what: "the doctor's own words / manner", re: /بنفسه|بنفسها|كلمة من الدكتور|بيسمع|بتسمع|بيشرح|بتشرح|بيشوفك|in person|himself|herself|\blistens?\b|explains? every/i },
  { what: "same doctor / on time / limited", re: /نفس الدكتور|نفس الطبيب|نفس الدكتورة|same doctor|اللي بيكشف هو اللي|examines you treats|بنلتزم|في ميعادك|بالدقيقة|\bon time\b|punctual|عدد محدود|limited number/i },
  { what: "outcome / safety", re: /من غير ألم|بدون ألم|مفيش ألم|من غير وجع|painless|pain-free|without pain|آمن|آمنة|\bsafe(?:ly)?\b|نتيجة مضمونة|100\s*[%٪]|الأفضل|أفضل عيادة|أفضل نتيجة|أحسن نتيجة|\bbest\b|number one|#1|leading/i },
  { what: "unhurried", re: /استعجال|وقت كافي|unhurried|no rush|without rushing|enough time/i },
  { what: "patch test", re: /تجربة على جزء|اختبار حساسية|اختبار صغير|تجربة صغيرة|patch test/i },
];

/**
 * Reviewed neutral phrases: lines that match a pattern above but state no fact about the clinic (an invitation, a
 * question, a description of what a visit is, the visitor's own choice). Each entry is a regex over the line; a line
 * passes when every pattern hit lies inside one of these matches.
 */
export const REVIEWED_NEUTRAL: RegExp[] = [
  // Labels of a visit's steps and of a button: they name a step, they do not promise it.
  /^(?:الاستقبال|المتابعة|Reception|Follow-up)$/i,
  /اتصل بالاستقبال|call reception/i,
  // What reception does when the visitor books (every clinic confirms a booking; no time is promised).
  /الاستقبال (?:بيأكد|بيقولك|بيرد)|حد من الاستقبال|اسأل الاستقبال|reception (?:confirms|tells you|replies|calls)|ask reception/i,
  // The site's own booking form and opening hours.
  /(?:احجز|بتحجز|الحجز|احجزه)[^.،]{0,40}في دقيقة|book[^.]{0,40}in a minute|خلال ساعات العمل|في مواعيد العمل|في ساعات العمل|(?:during|in) (?:opening|clinic|working|office) hours/i,
  /الحجز أونلاين مفتوح طول الوقت|online booking is (?:always )?open(?: all the time| around the clock)?/i,
  // Honest disclaimers about results.
  /كل حالة (?:ليها ظروفها|بتفرق عن التانية)|(?:every|each) case is different|results vary|النتيجة بتختلف من شخص للتاني|النتايج بتختلف من شخص للتاني/i,
  // The published page itself (consent of the photos' owners, qualifications listed on the page).
  /بموافقة مكتوبة من أصحابها|(?:with|by) (?:[a-z' ]{0,20})?written consent|agreed in writing/i,
  /المؤهلات والخبرة مكتوبة|(?:qualifications|credentials) and experience (?:are )?(?:listed|written|in writing)/i,
  // «دقيقة» meaning precise, not a minute.
  /بتفاصيل دقيقة/,
  // A services page naming what the clinic offers (follow-up visits as a service, not a promise).
  /^(?:الكشوفات|كشوفات)[^.]{0,40}والمتابعة\.$|^Visits[^.]{0,50}follow-ups\.$/i,
  // The WhatsApp form fills its own message.
  /الرسالة بتتكتب لوحدها|the message (?:writes|fills in) itself/i,
  // Emergency advice.
  /روح أقرب طوارئ على طول|go to the nearest (?:emergency department|A&E|ER) (?:right away|straight away)/i,
];

/** The claim patterns a line hits that the reviewed allow-list does not cover. */
export function claimHits(line: string): string[] {
  // The text as read: accent marks, line breaks («|») and bold marks out («في {accent:جلسة} واحدة» is «في جلسة واحدة»).
  let t = line.replace(/\{[a-z]+:([^}]*)\}/g, "$1").replace(/\s*\|\s*/g, " ").replace(/\*\*/g, "");
  for (const re of REVIEWED_NEUTRAL) t = t.replace(new RegExp(re.source, re.flags.includes("g") ? re.flags : re.flags + "g"), " ");
  return CLAIM_PATTERNS.filter((p) => p.re.test(t)).map((p) => p.what);
}

/**
 * Fix round 3 (P0-2, publish lint): the owner's own lines that read like a claim — any unbound text in the page draft
 * that hits a claim pattern (library lines are bound or reviewed, so a hit is the owner's text). A warning, not a block:
 * «تأكد إن ده حقيقي عن عيادتك».
 */
export function draftClaims(draft: unknown, lang: "ar" | "en" = "ar"): { phrase: string; what: string[] }[] {
  const out: { phrase: string; what: string[] }[] = [];
  const seen = new Set<string>();
  for (const l of draftLines(draft)) {
    if (l.bound || l.lang !== lang || seen.has(l.text)) continue;
    const what = claimHits(l.text);
    if (what.length) { seen.add(l.text); out.push({ phrase: l.text.replace(/\{[a-z]+:([^}]*)\}/g, "$1").replace(/\s*\|\s*/g, " ").replace(/\*\*/g, "").slice(0, 120), what }); }
  }
  return out;
}
