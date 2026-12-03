// Claim lint (fix round 2, critique P0-2): a deny-list of claim phrases (Arabic and English), each bound to the fact
// that backs it. A published page that says «واتساب» without a WhatsApp number, «معقّمة» without the clinic's «أدوات
// معقّمة» promise, «بموافقة أصحابها» without reviews… makes a promise the clinic never made. Used by the unit test
// (every template and landing with a facts-empty clinic) and by the editor's pre-publish check.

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
