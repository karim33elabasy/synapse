// Clinical · ad landing pages (art-direction § 5). Logo-only chrome, one goal, the phone action bar on.
//  · dental «عرض → واتساب» (recipe A): the price as the headline with the old price, instalments and validity, WhatsApp
//    first, a 3-field form beside it; what the offer includes; doctors; reviews; FAQ; branches; CTA band.
//  · internal medicine «كشف من غير طابور» (recipe B): statement + short form above the fold, the price list, how the
//    visit goes (steps with durations), doctors, numbers and standards, cost FAQ, branches, CTA band.
// Prices are EXAMPLES the clinic replaces; the page says they are confirmed when booking.
import { cls, col, d, el, eyebrow, h, lead, p, row, sec, T } from "../dsl.ts";
import { landing } from "./_site.ts";
import { pic } from "./_pics.ts";
import { doctors } from "./doctors.ts";
import { servicesList } from "./services_list.ts";
import { testimonials } from "./testimonials.ts";
import { statsTrust } from "./stats_trust.ts";
import { contact } from "./contact.ts";
import { cta } from "./cta.ts";

const qa = (q: [string, string], a: [string, string]) => ({ question: T(q[0], q[1]), answer: T(a[0], a[1]) });
const waFirst = (ar: string, en: string) => el("buttons", { fallback: true, items: [
  { label: T(ar, en), link: "@whatsapp", variant: "primary", size: "lg", icon: "whatsapp" },
  { label: T("اتصل بينا", "Call us"), link: "@call", variant: "outline", size: "lg" },
] });
const leadForm = (title: [string, string]) => el("form", { variant: "short_lead", title: T(title[0], title[1]), intro: T("سيب اسمك ورقمك ونكلمك خلال ساعات العمل.", "Leave your name and number; we call you during opening hours.") });

// ------------------------------------------------------------------------------------------------ dental offer
const dentalHero = sec({ anchor: "top" }, d({ pad: "normal" }, undefined, { pt: 5 }), [
  row("7-5", [
    col([
      eyebrow("عرض أول زيارة · {branch}", "First-visit offer · {branch}"),
      h("h1", "فحص أسنان كامل | {accent:بـ 650 جنيه}.", "A full dental check | {accent:for EGP 650}."),
      lead("كشف عند أخصائي، أشعة بانوراما رقمية، وجلسة تنظيف وتلميع — في زيارة واحدة.", "A specialist check-up, a digital panoramic X-ray and a scale and polish — in one visit."),
      p("بدل 950 جنيه · أي علاج بعده يتقسّط على 6 شهور · العرض لآخر الشهر · الأسعار أمثلة وبتتأكد عند الحجز",
        "Instead of EGP 950 · any treatment after it in 6 monthly instalments · until the end of the month · example prices, confirmed when booking", d({ fs: "sm" })),
      waFirst("احجز العرض على واتساب", "Book the offer on WhatsApp"),
    ], d({ gap: 5, valign: "center" }, undefined, { gap: 4 }, { anim: "fade-up" })),
    col([leadForm(["احجز مكانك في العرض", "Save your place"])], d({ valign: "center" })),
  ], d({ gap: 10, valign: "center" }, undefined, { gap: 7 })),
]);
const dentalIncluded = sec({ anchor: "included", surface: "sunken" }, d({ pad: "normal" }), [
  row("5-7", [
    col([pic("L_2gVd8o8WY", { ar: "4:5", mask: "round", phoneAr: "3:2", plate: "grid" })]),
    col([
      eyebrow("إيه اللي في العرض", "What is included"),
      h("h2", "تلات خطوات، {accent:وزيارة واحدة}.", "Three steps, {accent:one visit}."),
      el("list", { ordered: true, items: [
        { text: T("كشف عند أخصائي الأسنان وتقرير مكتوب بحالة كل سنة", "A specialist check-up with a written report on every tooth") },
        { text: T("أشعة بانوراما رقمية بتتبعتلك على واتساب", "A digital panoramic X-ray sent to you on WhatsApp") },
        { text: T("جلسة تنظيف جير وتلميع", "A scale and polish session") },
        { text: T("خطة علاج بالتكلفة لو محتاج أي حاجة بعدها", "A costed treatment plan if you need anything after") },
      ] }, cls(["hairline-list"])),
      p("العرض لأول زيارة بس، ومش بيتجمع مع عروض تانية. أي علاج إضافي بيتعمل بعد موافقتك على السعر.",
        "First visit only; not combined with other offers. Any extra treatment is done only after you agree to its price.", d({ fs: "sm" })),
    ], d({ gap: 5, valign: "center" })),
  ], d({ gap: 11 }, undefined, { gap: 6 })),
]);
const dentalFaq = sec({ anchor: "faq" }, d({ pad: "normal", rule: "top" }), [row("1", [col([el("faq", { variant: "split", title: T("أسئلة عن العرض", "About the offer"), items: [
  qa(["التنضيف بيوجع؟", "Does cleaning hurt?"], ["أغلب الناس بتحس بحساسية خفيفة بس. لو أسنانك حساسة قول للدكتور وهيستخدم مخدر موضعي.", "Most people feel only mild sensitivity. If your teeth are sensitive, tell the doctor and a local anaesthetic is used."]),
  qa(["الزيارة بتاخد قد إيه؟", "How long is the visit?"], ["حوالي ساعة: الكشف والأشعة ربع ساعة، والتنضيف نص ساعة.", "About an hour: check-up and X-ray 15 minutes, cleaning 30 minutes."]),
  qa(["لو طلع عندي علاج، لازم أعمله عندكم؟", "Must I be treated here?"], ["لأ. التقرير والأشعة بتوعك، وتقدر تاخدهم لأي دكتور.", "No. The report and X-ray are yours to take to any dentist."]),
  qa(["التقسيط إزاي؟", "How do instalments work?"], ["أي خطة علاج بعد العرض تقدر تقسّطها على 6 شهور. اسألنا على واتساب عن الشروط.", "Any treatment plan after the offer can be split over 6 months. Ask us on WhatsApp for the terms."]),
  qa(["العرض في أنهي فرع؟", "Which branch?"], ["في كل الفروع اللي تحت. اختار الأقرب ليك وإنت بتحجز.", "All the branches below. Pick the nearest when you book."]),
] })])])]);

export const landingDental = landing({
  key: "p_clinical_dental_offer", slug: "dental-offer",
  name: ["هبوط — عرض أسنان (واتساب)", "Landing — dental offer (WhatsApp)"],
  description: ["لإعلانات فيسبوك وإنستجرام: السعر في العنوان، التقسيط والمدة فوق، واتساب أولًا، فورم من 3 خانات.", "For Meta ads: the price in the headline, instalments and validity above the fold, WhatsApp first, a 3-field form."],
  title: ["عرض فحص الأسنان الكامل", "Full dental check offer"],
  sections: [dentalHero, dentalIncluded, testimonials, doctors, dentalFaq, contact, cta],
});

// ------------------------------------------------------------------------------------------------ internal medicine
const imHero = sec({ anchor: "top" }, d({ pad: "normal" }, undefined, { pt: 5 }), [
  row("7-5", [
    col([
      eyebrow("عيادة الباطنة · {branch}", "Internal medicine · {branch}"),
      h("h1", "كشف باطنة {accent:النهارده}، | من غير طابور.", "An internal medicine visit {accent:today}, | no queue."),
      lead("سكر، ضغط، معدة، أو تعب مش فاهم سببه: احجز ميعاد مع استشاري الباطنة، والتحاليل في نفس المكان.",
        "Diabetes, blood pressure, stomach trouble or tiredness you can't explain: book an internal medicine consultant, with the lab in the same place."),
      el("list", { icon: "check-circle", items: [
        { text: T("سعر الكشف معلن قبل ما تيجي", "The visit price is shown before you come") },
        { text: T("نتايج التحاليل بتتشرحلك مع الدكتور", "Lab results explained with the doctor") },
        { text: T("استشارة متابعة خلال أسبوعين", "A follow-up consultation within two weeks") },
      ] }, cls(["cols-2"])),
      waFirst("اسأل على واتساب", "Ask on WhatsApp"),
    ], d({ gap: 5, valign: "center" }, undefined, { gap: 4 }, { anim: "fade-up" })),
    col([leadForm(["احجز كشف الباطنة", "Book the visit"])], d({ valign: "center" })),
  ], d({ gap: 10, valign: "center" }, undefined, { gap: 7 })),
]);
const imSteps = sec({ anchor: "visit", surface: "sunken" }, d({ pad: "normal" }), [
  row("4-8", [
    col([eyebrow("الزيارة خطوة بخطوة", "The visit, step by step"), h("h2", "هتعرف كل حاجة {accent:قبل} ما تحصل.", "You know each step {accent:before} it happens.")], d({ gap: 4 })),
    col([el("list", { ordered: true, items: [
      { text: T("الحجز: تختار الميعاد والاستقبال بيأكد معاك (دقيقة)", "Booking: pick a time, reception confirms (1 minute)") },
      { text: T("الكشف: تاريخ مرضي وفحص كامل مع الاستشاري (20–30 دقيقة)", "Visit: history and full examination with the consultant (20–30 minutes)") },
      { text: T("التحاليل: في نفس المكان لو محتاجها، بسعر معلن (15 دقيقة)", "Tests: on site if needed, at a published price (15 minutes)") },
      { text: T("المتابعة: النتايج والخطة مع الدكتور، حضوري أو أونلاين", "Follow-up: results and the plan with the doctor, in person or online") },
    ] }, cls(["hairline-list"]))]),
  ], d({ gap: 11 }, undefined, { gap: 6 })),
]);
const imFaq = sec({ anchor: "faq" }, d({ pad: "normal", rule: "top" }), [row("1", [col([el("faq", { variant: "split", title: T("أسئلة عن التكلفة", "About the cost"), items: [
  qa(["الكشف بكام؟", "How much is the visit?"], ["سعر الكشف مكتوب في قائمة الأسعار فوق. الاستشارة خلال أسبوعين بنفس الحالة مجانًا.", "The visit price is in the list above. A follow-up within two weeks for the same complaint is free."]),
  qa(["التحاليل بتتحسب لوحدها؟", "Are tests extra?"], ["أيوه، والدكتور بيقولك تمن كل تحليل قبل ما تعمله. مش هتعمل حاجة مش محتاجها.", "Yes, and the doctor tells you each test's price first. You won't do anything you don't need."]),
  qa(["بتقبلوا التأمين؟", "Do you accept insurance?"], ["بنتعامل مع جهات تأمين ونقابات. ابعتلنا اسم جهتك على واتساب ونرد عليك.", "We work with several insurers and syndicates. Send us yours on WhatsApp."]),
  qa(["أقدر أكشف أونلاين؟", "Can I consult online?"], ["المتابعة ممكن تبقى أونلاين، لكن أول كشف لازم يبقى في العيادة.", "Follow-ups can be online; the first visit is in the clinic."]),
] })])])]);

export const landingInternal = landing({
  key: "p_clinical_internal_visit", slug: "internal-medicine",
  name: ["هبوط — كشف باطنة (طلب ميعاد)", "Landing — internal medicine visit"],
  description: ["لإعلانات جوجل: عنوان واضح وفورم قصير فوق، قائمة الأسعار، الزيارة خطوة بخطوة، الأطباء، الأرقام، أسئلة التكلفة.", "For Google Search ads: a clear statement and a short form above the fold, prices, the visit step by step, doctors, numbers, cost questions."],
  title: ["كشف باطنة من غير طابور", "Internal medicine, no queue"],
  sections: [imHero, imSteps, servicesList, doctors, statsTrust, imFaq, contact, cta],
});

export const LANDINGS = [landingDental, landingInternal];
