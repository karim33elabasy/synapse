// Warm · ad landing pages (art-direction § 5). Logo-only chrome, one goal, the phone action bar on.
//  · pediatrics «كشف أطفال النهارده» (recipe A for parents): the visit price with instalments for the package, WhatsApp
//    first, a 3-field form; the first visit step by step; doctors; parents' words; FAQ; branches; CTA band.
//  · physiotherapy «جلسة تقييم» (recipe A/C): the assessment price and a 10-session package in instalments above the
//    fold; the studio; the programme step by step; the specialist; patients' words; FAQ; branches; CTA band.
// Fix round: no price in an H1 or a sentence; the price is an example offer (hidden on publish until confirmed),
// instalments only with the clinic's instalments data.
import { col, d, el, ex, eyebrow, h, hint, lead, needs, p, row, sec, stackHead, stepsOf, T } from "../dsl.ts";
import { landing } from "./_site.ts";
import { pic } from "./_pics.ts";
import { firstVisit } from "./first_visit.ts";
import { doctors } from "./doctors.ts";
import { doctorsSpotlight } from "./doctors_spotlight.ts";
import { testimonials } from "./testimonials.ts";
import { faq } from "./faq.ts";
import { contact } from "./contact.ts";
import { cta } from "./cta.ts";

const qa = (q: [string, string], a: [string, string]) => ({ question: T(q[0], q[1]), answer: T(a[0], a[1]) });
const waFirst = (ar: string, en: string) => el("buttons", { fallback: true, items: [
  { label: T(ar, en), link: "@whatsapp", variant: "whatsapp_fill", size: "lg", icon: "whatsapp" },
  { label: T("اتصل بينا", "Call us"), link: "@call", variant: "outline", size: "lg" },
] });
const leadForm = (title: [string, string]) => el("form", { variant: "short_lead", title: T(title[0], title[1]), intro: T("سيبوا الاسم والرقم ونكلمكم نأكد الميعاد.", "Leave a name and number; we call to confirm.") });

// ------------------------------------------------------------------------------------------------ pediatrics
const pedHero = sec({ anchor: "top" }, d({ pad: "normal" }, undefined, { pt: 5 }), [
  row("7-5", [
    col([
      eyebrow("عيادة أطفال · {branch}", "Children's clinic · {branch}"),
      h("h1", "كشف أطفال النهارده، | {accent:بهدوء}.", "A children's visit today, | {accent:calmly}."),
      lead("دكتور أطفال بياخد وقته مع الطفل ومعاكم، ويشرح كل حاجة بالراحة.",
        "A paediatrician who takes time with your child and with you, and explains everything calmly."),
      el("list", { icon: "check-circle", items: [
        { text: T("مواعيد بالحجز، من غير طابور", "Visits by appointment, no queue") },
        { text: T("رد على أسئلتكم على واتساب", "Answers to your questions on WhatsApp") },
      ] }),
      ex(el("offer", { variant: "band", title: T("كشف أطفال", "Children's visit"), price: 400, note: T("السعر يبدأ من، والنهائي بعد الكشف.", "Starting price; the final price after the check-up.") })),
      hint("اكتب سعر الكشف بتاعك أو امسح السطر ده.", "Type your own visit price or delete this line."),
      waFirst("احجز على واتساب", "Book on WhatsApp"),
    ], d({ gap: 5, valign: "center" }, undefined, { gap: 4 }, { anim: "fade-up" })),
    col([leadForm(["احجزوا ميعاد", "Book a visit"])], d({ valign: "center" })),
  ], d({ gap: 10, valign: "center" }, undefined, { gap: 7 })),
]);

export const landingPediatrics = landing({
  key: "p_warm_pediatrics_visit", slug: "kids-visit",
  name: ["هبوط — كشف أطفال (واتساب)", "Landing — children's visit (WhatsApp)"],
  description: ["لإعلانات الأهالي: الوعد والسعر (لما تأكده) فوق، واتساب أولًا، فورم قصير، أول زيارة خطوة بخطوة، كلام الأهالي.", "For parent-targeted ads: the promise and the price (once confirmed) above the fold, WhatsApp first, a short form, the first visit step by step, parents' words."],
  title: ["كشف أطفال بهدوء", "A calm children's visit"],
  sections: [pedHero, firstVisit, testimonials, doctors, faq, contact, cta],
});

// ------------------------------------------------------------------------------------------------ physiotherapy
const phyHero = sec({ anchor: "top" }, d({ pad: "normal" }, undefined, { pt: 5 }), [
  row("7-5", [
    col([
      eyebrow("علاج طبيعي · {branch}", "Physiotherapy · {branch}"),
      h("h1", "ابدأ بجلسة | {accent:تقييم}.", "Start with an | {accent:assessment}."),
      lead("أخصائي بيقيّم الألم والحركة، ويكتبلك برنامج بعدد الجلسات والمدة قبل ما تبدأ.",
        "A specialist assesses your pain and movement and writes a programme with sessions and duration before you start."),
      el("list", { icon: "check-circle", items: [
        { text: T("برنامج مكتوب بعدد الجلسات والمدة", "A written programme with sessions and duration") },
        { text: T("تمارين للبيت متصوّرة ومكتوبة", "Home exercises, filmed and written") },
      ] }),
      ex(el("offer", { variant: "band", title: T("جلسة تقييم", "Assessment session"), price: 350, note: T("السعر يبدأ من، والنهائي بعد التقييم.", "Starting price; the final price after the assessment.") })),
      needs(p("الباقات الطويلة ممكن تتقسّط، اسألنا عن التفاصيل.", "Longer packages can be paid in instalments; ask us for details.", d({ fs: "sm" })), "instalments"),
      waFirst("احجز التقييم على واتساب", "Book on WhatsApp"),
    ], d({ gap: 5, valign: "center" }, undefined, { gap: 4 }, { anim: "fade-up" })),
    col([leadForm(["احجز جلسة التقييم", "Book the assessment"])], d({ valign: "center" })),
  ], d({ gap: 10, valign: "center" }, undefined, { gap: 7 })),
]);
export const phyProgramme = sec({ anchor: "programme", surface: "sunken" }, d({ pad: "normal" }), [
  row("7-5", [
    col([
      eyebrow("البرنامج", "The programme"),
      h("h2", "من أول تقييم | لحد آخر {accent:جلسة}.", "From the first assessment | to the last {accent:session}."),
      stepsOf([
        ["التقييم: الألم، الحركة، والأشعة لو موجودة (45 دقيقة)", "Assessment: pain, movement and any scans (45 minutes)"],
        ["الخطة: عدد الجلسات والمدة والتكلفة مكتوبين", "The plan: sessions, duration and cost in writing"],
        ["الجلسات: علاج يدوي وتمارين وأجهزة حسب الحالة (45–60 دقيقة)", "Sessions: manual therapy, exercise and devices as needed (45–60 minutes)"],
        ["المتابعة: إعادة تقييم كل 5 جلسات وتمارين للبيت", "Review: reassessment every 5 sessions, home exercises"],
      ]),
    ], d({ gap: 5, valign: "center" })),
    col([pic("uLWW09LLG04", { ar: "4:5", mask: "round", phoneAr: "4:3", plate: "rings" })]),
  ], d({ gap: 11, valign: "center" }, undefined, { gap: 6 })),
]);
export const phyReviews = sec({ anchor: "reviews" }, d({ pad: "normal" }), [
  stackHead(["من المرضى", "From patients"], ["خطوة صغيرة | كل {accent:أسبوع}.", "A small step | every {accent:week}."], ["منشور بموافقة أصحابه، من غير تعديل.", "Published with consent, unedited."]),
  row("1", [col([el("testimonials", { variant: "cards", items: [
    { text: T("الأخصائي شرحلي سبب الألم قبل أي جلسة، وكتبلي تمارين أعملها في البيت.", "The specialist explained the cause of the pain before any session and wrote me exercises for home."), name: "كريم ح.", consented: true },
    { text: T("بعد عملية الركبة كنت خايفة أتحرك. البرنامج كان واضح وكل أسبوع فيه خطوة جديدة.", "After knee surgery I was afraid to move. The programme was clear, with a new step each week."), name: "سلوى ع.", consented: true },
    { text: T("المواعيد مظبوطة والمكان واسع ونضيف، والتمارين كانت سهلة أكمّلها في البيت.", "On-time appointments, a spacious clean place, and exercises easy to keep up at home."), name: "طارق م.", consented: true },
  ] })])], d({ mt: 8 }, undefined, { mt: 6 })),
]);
export const phyFaq = sec({ anchor: "faq" }, d({ pad: "normal", rule: "top" }), [row("1", [col([el("faq", { title: T("أسئلة عن الجلسات", "About the sessions"), items: [
  qa(["محتاج تحويل من دكتور؟", "Do I need a referral?"], ["مش لازم. لو معاك أشعة أو تقرير هاته، ولو الحالة محتاجة دكتور عظام هنقولك.", "No. Bring any scans or reports; if you need an orthopaedic doctor we will tell you."]),
  qa(["كام جلسة هحتاج؟", "How many sessions?"], ["ده بيتحدد في التقييم حسب الحالة، وبيتكتبلك في الخطة. مفيش رقم ثابت لكل الناس.", "It is set at the assessment for your case and written in the plan. There is no fixed number."]),
  qa(["الجلسة بتوجع؟", "Do sessions hurt?"], ["ممكن تحس بشد أو تعب خفيف بعد التمارين. قول للأخصائي وهو بيظبط الشدة.", "You may feel some stretch or mild tiredness after exercise. Tell the specialist and the intensity is adjusted."]),
  qa(["ألبس إيه؟", "What should I wear?"], ["هدوم مريحة تسمح بالحركة، وكوتشي.", "Comfortable clothes you can move in, and trainers."]),
] })])])]);

export const landingPhysio = landing({
  key: "p_warm_physio_assessment", slug: "physio-assessment",
  name: ["هبوط — جلسة تقييم علاج طبيعي", "Landing — physiotherapy assessment"],
  description: ["لإعلانات العلاج الطبيعي: جلسة التقييم فوق، واتساب أولًا، فورم قصير، البرنامج خطوة بخطوة، الأخصائي، آراء.", "For physiotherapy ads: the assessment above the fold, WhatsApp first, a short form, the programme, the specialist, reviews."],
  title: ["جلسة تقييم علاج طبيعي", "Physiotherapy assessment"],
  sections: [phyHero, phyProgramme, phyReviews, doctorsSpotlight, phyFaq, contact, cta],
});

export const LANDINGS = [landingPediatrics, landingPhysio];
