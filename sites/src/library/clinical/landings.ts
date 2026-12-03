// Clinical · ad landing pages (art-direction § 5). Logo-only chrome, one goal, the phone action bar on.
//  · dental «عرض → واتساب» (recipe A): the price as the headline with the old price, instalments and validity, WhatsApp
//    first, a 3-field form beside it; what the offer includes; doctors; reviews; FAQ; branches; CTA band.
//  · internal medicine «كشف من غير طابور» (recipe B): statement + short form above the fold, the price list, how the
//    visit goes (steps with durations), doctors, numbers and standards, cost FAQ, branches, CTA band.
// Fix round: no price in an H1 or a sentence; prices live in example offer cards (hidden on publish until confirmed).
import { T, cls, col, d, el, ex, eyebrow, h, hint, lead, needs, p, row, sec, stepsOf } from "../dsl.ts";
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
  { label: T(ar, en), link: "@whatsapp", variant: "whatsapp_fill", size: "lg", icon: "whatsapp" },
  { label: T("اتصل بينا", "Call us"), link: "@call", variant: "outline", size: "lg" },
] });
const leadForm = (title: [string, string]) => el("form", { variant: "short_lead", title: T(title[0], title[1]), intro: T("سيب اسمك ورقمك ونكلمك خلال ساعات العمل.", "Leave your name and number; we call you during opening hours.") });

// ------------------------------------------------------------------------------------------------ dental offer
const dentalHero = sec({ anchor: "top" }, d({ pad: "normal" }, undefined, { pt: 5 }), [
  row("7-5", [
    col([
      eyebrow("فحص أسنان · {branch}", "Dental check · {branch}"),
      h("h1", "فحص أسنان كامل، | {accent:في زيارة واحدة}.", "A full dental check, | {accent:in one visit}."),
      lead("كشف عند أخصائي، أشعة بانوراما رقمية، وجلسة تنظيف وتلميع — في زيارة واحدة.", "A specialist check-up, a digital panoramic X-ray and a scale and polish — in one visit."),
      ex(el("offer", { variant: "band", title: T("فحص كامل + أشعة + تنظيف", "Full check + X-ray + cleaning"), price: 650, old_price: 950, note: T("السعر يبدأ من، والنهائي بعد الكشف.", "Starting price; the final price after the check-up.") })),
      hint("اكتب سعرك وتاريخ انتهاء العرض في كارت العرض، أو امسحه.", "Type your price and the offer's end date in the offer card, or delete it."),
      needs(p("أي خطة علاج بعدها ممكن تتقسّط، اسألنا عن التفاصيل.", "Any treatment plan after it can be paid in instalments; ask us for details.", d({ fs: "sm" })), "instalments"),
      waFirst("احجز العرض على واتساب", "Book the offer on WhatsApp"),
    ], d({ gap: 5, valign: "center" }, undefined, { gap: 4 }, { anim: "fade-up" })),
    col([leadForm(["احجز مكانك في العرض", "Save your place"])], d({ valign: "center" })),
  ], d({ gap: 10, valign: "center" }, undefined, { gap: 7 })),
]);
export const dentalIncluded = sec({ anchor: "included", surface: "sunken" }, d({ pad: "normal" }), [
  row("5-7", [
    col([pic("L_2gVd8o8WY", { ar: "4:5", mask: "round", phoneAr: "3:2", plate: "grid" })]),
    col([
      eyebrow("إيه اللي في العرض", "What is included"),
      h("h2", "أربع حاجات، {accent:في زيارة واحدة}.", "Four things, {accent:one visit}."),
      stepsOf([
        ["الكشف: عند أخصائي الأسنان، وتقرير مكتوب بحالة كل سنة", "Check-up: with a dental specialist, and a written report on every tooth"],
        ["الأشعة: بانوراما رقمية بتتبعتلك على واتساب", "X-ray: a digital panoramic, sent to you on WhatsApp"],
        ["التنظيف: جلسة إزالة جير وتلميع", "Cleaning: a scale and polish session"],
        ["الخطة: علاج بالتكلفة لو محتاج أي حاجة بعدها", "The plan: costed treatment if you need anything after"],
      ]),
      p("أي علاج إضافي بيتعمل بعد موافقتك على السعر.", "Any extra treatment is done only after you agree to its price.", d({ fs: "sm" })),
    ], d({ gap: 5, valign: "center" })),
  ], d({ gap: 11 }, undefined, { gap: 6 })),
]);
const dentalFaq = sec({ anchor: "faq" }, d({ pad: "normal", rule: "top" }), [row("1", [col([el("faq", { title: T("أسئلة عن الفحص", "About the check"), items: [
  qa(["التنضيف بيوجع؟", "Does cleaning hurt?"], ["أغلب الناس بتحس بحساسية خفيفة بس. لو أسنانك حساسة قول للدكتور وهيستخدم مخدر موضعي.", "Most people feel only mild sensitivity. If your teeth are sensitive, tell the doctor and a local anaesthetic is used."]),
  qa(["الزيارة بتاخد قد إيه؟", "How long is the visit?"], ["حوالي ساعة: الكشف والأشعة ربع ساعة، والتنضيف نص ساعة.", "About an hour: check-up and X-ray 15 minutes, cleaning 30 minutes."]),
  qa(["لو طلع عندي علاج، لازم أعمله عندكم؟", "Must I be treated here?"], ["لأ. التقرير والأشعة بتوعك، وتقدر تاخدهم لأي دكتور.", "No. The report and X-ray are yours to take to any dentist."]),
  qa(["في أنهي فرع؟", "Which branch?"], ["اختار الفرع الأقرب ليك وإنت بتحجز.", "Pick the nearest branch when you book."]),
] })])])]);

export const landingDental = landing({
  key: "p_clinical_dental_offer", slug: "dental-offer",
  name: ["هبوط — عرض أسنان (واتساب)", "Landing — dental offer (WhatsApp)"],
  description: ["لإعلانات فيسبوك وإنستجرام: الفحص في العنوان، كارت السعر (لما تأكده) فوق، واتساب أولًا، فورم من 3 خانات.", "For Meta ads: the check in the headline, the price card (once confirmed) above the fold, WhatsApp first, a 3-field form."],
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
export const imSteps = sec({ anchor: "visit", surface: "sunken" }, d({ pad: "normal" }), [
  row("4-8", [
    col([eyebrow("الزيارة خطوة بخطوة", "The visit, step by step"), h("h2", "هتعرف كل حاجة {accent:قبل} ما تحصل.", "You know each step {accent:before} it happens.")], d({ gap: 4 })),
    col([stepsOf([
      ["الحجز: تختار الميعاد والاستقبال بيأكد معاك (دقيقة)", "Booking: pick a time, reception confirms (1 minute)"],
      ["الكشف: تاريخ مرضي وفحص كامل مع الاستشاري (20–30 دقيقة)", "Visit: history and full examination with the consultant (20–30 minutes)"],
      ["التحاليل: في نفس المكان لو محتاجها، بسعر معلن (15 دقيقة)", "Tests: on site if needed, at a published price (15 minutes)"],
      ["المتابعة: النتايج والخطة مع الدكتور، حضوري أو أونلاين", "Follow-up: results and the plan with the doctor, in person or online"],
    ])]),
  ], d({ gap: 11 }, undefined, { gap: 6 })),
]);
const imFaq = sec({ anchor: "faq" }, d({ pad: "normal", rule: "top" }), [row("1", [col([el("faq", { title: T("أسئلة عن التكلفة", "About the cost"), items: [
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
