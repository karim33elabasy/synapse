// Clinical · ad landing pages (art-direction § 5). Logo-only chrome, one goal, the phone action bar on.
//  · dental «عرض → واتساب» (recipe A): the price as the headline with the old price, instalments and validity, WhatsApp
//    first, a 3-field form beside it; what the offer includes; doctors; reviews; FAQ; branches; CTA band.
//  · internal medicine «كشف من غير طابور» (recipe B): statement + short form above the fold, the price list, how the
//    visit goes (steps with durations), doctors, numbers and standards, cost FAQ, branches, CTA band.
// Fix round 3: the dental page is a bundle (owner offer price or a price-free list); no price in an H1 or a sentence; prices live in example offer cards (hidden on publish until confirmed).
import { T, cls, col, d, el, eyebrow, h, lead, needs, p, row, sec, stepsOf } from "../dsl.ts";
import { sellH1, sellOffer, sellPhoto, sells } from "../sell.ts";
import { landing } from "./_site.ts";
import { pic } from "./_pics.ts";
import { doctors } from "./doctors.ts";
import { servicesList } from "./services_list.ts";
import { testimonials } from "./testimonials.ts";
import { statsTrust } from "./stats_trust.ts";
import { contact } from "./contact.ts";
import { cta } from "./cta.ts";

const qa = (q: [string, string], a: [string, string]) => ({ question: T(q[0], q[1]), answer: T(a[0], a[1]) });
const leadForm = (title: [string, string]) => el("form", { variant: "short_lead", title: T(title[0], title[1]), intro: T("سيب اسمك ورقمك ونكلمك نأكد الميعاد.", "Leave your name and number and we call to confirm a time.") });

// ------------------------------------------------------------------------------------------------ dental offer
const dentalHero = sec({ anchor: "top" }, d({ pad: "normal" }, undefined, { pt: 5 }), [
  row("7-5", [
    col([
      eyebrow("فحص أسنان · {branch}", "Dental check · {branch}"),
      sellH1(["فحص أسنان كامل، | {accent:في زيارة واحدة}.", "A full dental check, | {accent:in one visit}."]),
      sellPhoto(pic("z8BIWPwV3zo", { ar: "16:9", mask: "round", plate: "grid" })),
      sellOffer({ title: ["فحص كامل وأشعة وتنظيف", "Full check, X-ray and cleaning"], price: 650, old: 950 }),
      lead("كشف، أشعة، وجلسة تنظيف وتلميع — في زيارة واحدة.", "A check-up, an X-ray and a scale and polish — in one visit.", d({ fs: "md", maxw: 560 })),
      needs(p("أي خطة علاج بعدها ممكن تتقسّط، اسألنا عن التفاصيل.", "Any treatment plan after it can be paid in instalments; ask us for details.", d({ fs: "sm" })), "instalments"),
    ], d({ gap: 5, valign: "center" }, undefined, { gap: 4 }, { anim: "fade-up" })),
    col([leadForm(["احجز ميعاد الفحص", "Book your check-up"])], d({ valign: "center" })),
  ], d({ gap: 10, valign: "center" }, undefined, { gap: 7 })),
]);
export const dentalIncluded = sec({ anchor: "included", surface: "sunken" }, d({ pad: "normal" }), [
  row("5-7", [
    col([pic("BiknMFl7iOw", { ar: "4:5", mask: "round", phoneAr: "3:2", plate: "grid" })]),
    col([
      eyebrow("إيه اللي في الزيارة", "What is included"),
      h("h2", "أربع حاجات، {accent:في زيارة واحدة}.", "Four things, {accent:one visit}."),
      stepsOf([
        ["الكشف: الدكتور بيبص على كل سنة ويقولك حالتها", "Check-up: the dentist looks at every tooth and tells you where it stands"],
        ["الأشعة: صورة لفكك كله تتشاف مع الدكتور", "X-ray: a picture of your whole jaw, read with the dentist"],
        ["التنظيف: جلسة إزالة جير وتلميع", "Cleaning: a scale and polish session"],
        ["الخطة: لو محتاج علاج، تعرف هو إيه قبل ما تقرر", "The plan: if you need treatment, you know what it is before you decide"],
      ]),
      needs(p("أي علاج إضافي بيتعمل بعد موافقتك على السعر.", "Any extra treatment is done only after you agree to its price.", d({ fs: "sm" })), "promise:agreed_price"),
    ], d({ gap: 5, valign: "center" })),
  ], d({ gap: 11 }, undefined, { gap: 6 })),
]);
const dentalFaq = sec({ anchor: "faq" }, d({ pad: "normal", rule: "top" }), [row("1", [col([el("faq", { title: T("أسئلة عن الفحص", "About the check"), items: [
  qa(["التنضيف بيوجع؟", "Does cleaning hurt?"], ["أغلب الناس بتحس بحساسية خفيفة بس. لو أسنانك حساسة قول للدكتور وهيستخدم مخدر موضعي.", "Most people feel only mild sensitivity. If your teeth are sensitive, tell the doctor and a local anaesthetic is used."]),
  qa(["الزيارة بتاخد قد إيه؟", "How long is the visit?"], ["بتفرق من حد للتاني؛ الاستقبال بيقولك المدة وهو بيأكد الميعاد.", "It varies from person to person; reception tells you how long when confirming."]),
  qa(["لو طلع عندي علاج، لازم أعمله عندكم؟", "Must I be treated here?"], ["لأ. القرار قرارك، وتقدر تطلب نسخة من الأشعة.", "No. The decision is yours, and you can ask for a copy of the X-ray."]),
  qa(["في أنهي فرع؟", "Which branch?"], ["اختار الفرع الأقرب ليك وإنت بتحجز.", "Pick the nearest branch when you book."]),
] })])])]);

export const landingDental = landing({
  key: "p_clinical_dental_offer", slug: "dental-offer",
  name: ["هبوط — عرض أسنان (واتساب)", "Landing — dental offer (WhatsApp)"],
  description: ["لإعلانات فيسبوك وإنستجرام: الفحص في العنوان، كارت السعر (لما تأكده) فوق، واتساب أولًا، فورم من 3 خانات.", "For Meta ads: the check in the headline, the price card (once confirmed) above the fold, WhatsApp first, a 3-field form."],
  title: ["عرض فحص الأسنان الكامل", "Full dental check offer"],
  sections: [dentalHero, dentalIncluded, testimonials, doctors, dentalFaq, contact, cta],
  page: sells("فحص|كشف|تنظيف|check|clean", "dental", true),
});

// ------------------------------------------------------------------------------------------------ internal medicine
const imHero = sec({ anchor: "top" }, d({ pad: "normal" }, undefined, { pt: 5 }), [
  row("7-5", [
    col([
      eyebrow("عيادة الباطنة · {branch}", "Internal medicine · {branch}"),
      sellH1(["كشف باطنة {accent:بميعاد}، | من غير طابور.", "An internal medicine visit {accent:by appointment}, | no queue."], ["{service} {accent:بميعاد}، | من غير طابور.", "{service} {accent:by appointment}, | no queue."]),
      sellPhoto(pic("tl447mekwuQ", { ar: "16:9", mask: "round", plate: "grid" })),
      sellOffer({ title: ["كشف عند استشاري الباطنة", "A visit with the internal medicine consultant"], price: 400 }),
      lead("سكر، ضغط، معدة، أو تعب مش فاهم سببه: احجز ميعاد مع استشاري الباطنة.",
        "Diabetes, blood pressure, stomach trouble or tiredness you can't explain: book an internal medicine consultant.", d({ fs: "md", maxw: 560 })),
      el("list", { icon: "check-circle", items: [
        { text: T("نتايج التحاليل بتتشرحلك مع الدكتور", "Lab results explained with the doctor"), requires: "promise:explained" },
        { text: T("استشارة متابعة خلال أسبوعين", "A follow-up consultation within two weeks"), requires: "promise:follow_up" },
      ] }, cls(["cols-2"])),
    ], d({ gap: 5, valign: "center" }, undefined, { gap: 4 }, { anim: "fade-up" })),
    col([leadForm(["احجز كشف الباطنة", "Book the visit"])], d({ valign: "center" })),
  ], d({ gap: 10, valign: "center" }, undefined, { gap: 7 })),
]);
export const imSteps = sec({ anchor: "visit", surface: "sunken" }, d({ pad: "normal" }), [
  row("4-8", [
    col([eyebrow("الزيارة خطوة بخطوة", "The visit, step by step"), h("h2", "هتعرف كل حاجة {accent:قبل} ما تحصل.", "You know each step {accent:before} it happens.")], d({ gap: 4 })),
    col([stepsOf([
      ["الحجز: تختار الميعاد والاستقبال بيأكد معاك", "Booking: pick a time, reception confirms"],
      ["الكشف: تاريخ مرضي وفحص مع الدكتور", "Visit: history and examination with the doctor"],
      ["التحاليل: لو الدكتور شاف إنك محتاجها", "Tests: if the doctor finds you need them"],
      ["المتابعة: النتايج والخطة مع الدكتور", "Follow-up: results and the plan with the doctor", "promise:follow_up"],
    ])]),
  ], d({ gap: 11 }, undefined, { gap: 6 })),
]);
const imFaq = sec({ anchor: "faq" }, d({ pad: "normal", rule: "top" }), [row("1", [col([el("faq", { title: T("أسئلة عن التكلفة", "About the cost"), items: [
  qa(["الكشف بكام؟", "How much is the visit?"], ["لو الكشف ليه سعر منشور هتلاقيه في القائمة فوق، وإلا الاستقبال بيقولك وهو بيأكد الميعاد.", "If the visit has a published price it is in the list above; otherwise reception tells you when confirming."]),
  qa(["التحاليل بتتحسب لوحدها؟", "Are tests extra?"], ["أيوه، اسأل عن سعر أي تحليل قبل ما تعمله.", "Yes; ask the price of any test before you do it."]),
  qa(["بتقبلوا التأمين؟", "Do you accept insurance?"], ["ابعتلنا اسم جهة التأمين على واتساب ونرد عليك بالتغطية.", "Send us your insurer on WhatsApp and we confirm the cover."]),
  qa(["أقدر أكشف أونلاين؟", "Can I consult online?"], ["أول كشف في العيادة؛ اسأل الاستقبال عن الزيارات اللي بعده.", "The first visit is in the clinic; ask reception about later visits."]),
] })])])]);

export const landingInternal = landing({
  key: "p_clinical_internal_visit", slug: "internal-medicine",
  name: ["هبوط — كشف باطنة (طلب ميعاد)", "Landing — internal medicine visit"],
  description: ["لإعلانات جوجل: عنوان واضح وفورم قصير فوق، قائمة الأسعار، الزيارة خطوة بخطوة، الأطباء، الأرقام، أسئلة التكلفة.", "For Google Search ads: a clear statement and a short form above the fold, prices, the visit step by step, doctors, numbers, cost questions."],
  title: ["كشف باطنة من غير طابور", "Internal medicine, no queue"],
  sections: [imHero, imSteps, servicesList, doctors, statsTrust, imFaq, contact, cta],
  page: sells("باطن|internal medicine|internist", "general"),
});

export const LANDINGS = [landingDental, landingInternal];
