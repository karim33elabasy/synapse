// Atelier · two ad landing pages (art-direction § 5). Both: no main nav (chrome minimal), one goal, the phone action
// bar, WhatsApp-first, the offer or the price above the fold, a short form, trust, and an honest urgency line.
//   A «عرض → واتساب»  cosmetic dentistry (cleaning + laser whitening): offer hero → before / after → what is included →
//                     the doctor → a patient's words → FAQ → branches → closing band.
//   B «طلب سعر»       dermatology (skin sessions): request-form hero → the price index → the steps → the doctors → trust
//                     → FAQ → branches with the call-back form → closing band.
import { heroOffer } from "./hero_offer.ts";
import { heroLead } from "./hero_lead.ts";
import { trustResults } from "./trust_results.ts";
import { offerCard } from "./offer_card.ts";
import { doctorsLetter } from "./doctors_letter.ts";
import { trustReviews } from "./trust_reviews.ts";
import { faqSplit } from "./faq_split.ts";
import { contactBranches } from "./contact_visit.ts";
import { servicesIndex } from "./services_index.ts";
import { contentSteps } from "./content_steps.ts";
import { doctors } from "./doctors.ts";
import { offerSkin } from "./offer_skin.ts";
import { trustLedger } from "./trust_ledger.ts";
import { col, ctas, d, h, p, row, sec } from "../dsl.ts";
import { landing, waFirst } from "./kit.ts";
import { sells } from "../sell.ts";

/** The closing band of a landing: the offer's urgency in one line (no invented date), WhatsApp first. */
const lastCall = (ar: string, en: string, small: [string, string], wa = true) => sec({ anchor: "last", surface: "dark" }, d({ pad: "airy", align: "center" }), [row("1", [col([
  h("h2", ar, en),
  wa ? waFirst("احجز على واتساب", "Book on WhatsApp") : ctas("ابعت طلبك", "Send your request"),
  p(small[0], small[1], d({ fs: "sm", color: "muted" })),
], d({ gap: 6, align: "center", maxw: 880 }))])]);

export const LANDINGS = [
  landing({
    key: "p_atelier_whitening", slug: "whitening",
    name: ["هبوط — عرض تبييض (أتيليه)", "Landing — whitening offer (Atelier)"],
    description: ["إعلان فيسبوك/إنستجرام: العرض والسعر (لما تأكده) فوق، واتساب أولاً، قبل وبعد، الدكتور، الأسئلة والفروع.",
      "Meta ad: the offer and its price (once confirmed) above the fold, WhatsApp first, before / after, the doctor, FAQ and branches."],
    title: ["عرض التبييض", "Whitening offer"], seo: ["تنظيف وتبييض في زيارة واحدة — احجز على واتساب.", "Scaling and whitening in one visit — book on WhatsApp."],
    sections: [heroOffer, trustResults, doctorsLetter, trustReviews, faqSplit, contactBranches,
      lastCall("ابتسامة أفتح تبدأ بكشف — {accent:احجز} مكانك.", "A brighter smile starts with a check-up — {accent:book} your place.",
        ["الاستقبال بيأكد الميعاد معاك قبل ما تيجي.", "Reception confirms your visit before you come."])],
    page: sells("تبييض|whiten", "dental"),
  }),
  landing({
    key: "p_atelier_skin_price", slug: "skin",
    name: ["هبوط — طلب سعر جلسات البشرة (أتيليه)", "Landing — skin treatment price request (Atelier)"],
    description: ["إعلان بحث جوجل: فورم طلب سعر فوق، قائمة الأسعار، الخطوات، الأطباء، ليه تطمن، الأسئلة والفروع.",
      "Google search ad: a price request form above the fold, the price list, the steps, the doctors, trust, FAQ and branches."],
    title: ["أسعار جلسات البشرة", "Skin treatment prices"], seo: ["اعرف سعر جلستك قبل ما تيجي — سيب رقمك ونكلمك.", "Know your price before you come — leave your number and we call."],
    sections: [heroLead, offerSkin, servicesIndex, contentSteps, doctors, trustLedger, faqSplit, contactBranches,
      lastCall("اعرف سعر جلستك {accent:قبل} ما تبدأ.", "Know your session's price {accent:before} you start.",
        ["سيب رقمك وهنكلمك في مواعيد العيادة.", "Leave your number and we call you during clinic hours."], false)],
    page: sells("بشر|تقشير|تنظيف|ميزو|فيشيال|skin|peel|facial|meso", "derma"),
  }),
];
