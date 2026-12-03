// Warm · ad landing pages (art-direction § 5). Logo-only chrome, one goal, the phone action bar on.
//  · pediatrics «كشف أطفال النهارده» (recipe A for parents): the visit price with instalments for the package, WhatsApp
//    first, a 3-field form; the first visit step by step; doctors; parents' words; FAQ; branches; CTA band.
//  · physiotherapy «جلسة تقييم» (recipe A/C): the assessment price and a 10-session package in instalments above the
//    fold; the studio; the programme step by step; the specialist; patients' words; FAQ; branches; CTA band.
// Prices are EXAMPLES the clinic replaces; the page says they are confirmed when booking.
import { cls, col, d, el, eyebrow, h, lead, p, row, sec, stackHead, T } from "../dsl.ts";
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
  { label: T(ar, en), link: "@whatsapp", variant: "primary", size: "lg", icon: "whatsapp" },
  { label: T("اتصل بينا", "Call us"), link: "@call", variant: "outline", size: "lg" },
] });
const leadForm = (title: [string, string]) => el("form", { variant: "short_lead", title: T(title[0], title[1]), intro: T("سيبوا الاسم والرقم ونكلمكم نأكد الميعاد.", "Leave a name and number; we call to confirm.") });

// ------------------------------------------------------------------------------------------------ pediatrics
const pedHero = sec({ anchor: "top" }, d({ pad: "normal" }, undefined, { pt: 5 }), [
  row("7-5", [
    col([
      eyebrow("عيادة أطفال · {branch}", "Children's clinic · {branch}"),
      h("h1", "كشف أطفال {accent:النهارده}، | بهدوء.", "A children's visit {accent:today}, | calmly."),
      lead("دكتورة أطفال بتاخد وقتها مع الطفل ومعاكم. الكشف 400 جنيه، والإعادة خلال أسبوع من غير رسوم.",
        "A paediatrician who takes her time with your child and with you. The visit is EGP 400, a follow-up within a week is free."),
      el("list", { icon: "check-circle", items: [
        { text: T("باقة متابعة السنة الأولى تتقسّط كل 3 شهور", "First-year package in quarterly instalments") },
        { text: T("رد على أسئلتكم على واتساب", "Answers to your questions on WhatsApp") },
      ] }),
      p("الأسعار أمثلة وبتتأكد عند الحجز.", "Prices are examples, confirmed when you book.", d({ fs: "sm" })),
      waFirst("احجز على واتساب", "Book on WhatsApp"),
    ], d({ gap: 5, valign: "center" }, undefined, { gap: 4 }, { anim: "fade-up" })),
    col([leadForm(["احجزوا ميعاد", "Book a visit"])], d({ valign: "center" })),
  ], d({ gap: 10, valign: "center" }, undefined, { gap: 7 })),
]);

export const landingPediatrics = landing({
  key: "p_warm_pediatrics_visit", slug: "kids-visit",
  name: ["هبوط — كشف أطفال (واتساب)", "Landing — children's visit (WhatsApp)"],
  description: ["لإعلانات الأهالي: سعر الكشف والإعادة فوق، واتساب أولًا، فورم قصير، أول زيارة خطوة بخطوة، كلام الأهالي.", "For parent-targeted ads: the visit price and free follow-up above the fold, WhatsApp first, a short form, the first visit step by step, parents' words."],
  title: ["كشف أطفال بهدوء", "A calm children's visit"],
  sections: [pedHero, firstVisit, testimonials, doctors, faq, contact, cta],
});

// ------------------------------------------------------------------------------------------------ physiotherapy
const phyHero = sec({ anchor: "top" }, d({ pad: "normal" }, undefined, { pt: 5 }), [
  row("7-5", [
    col([
      eyebrow("علاج طبيعي · {branch}", "Physiotherapy · {branch}"),
      h("h1", "جلسة تقييم | {accent:بـ 350 جنيه}.", "An assessment | {accent:for EGP 350}."),
      lead("أخصائي بيقيّم الألم والحركة، ويكتبلك برنامج بعدد الجلسات والمدة قبل ما تبدأ.",
        "A specialist assesses your pain and movement and writes a programme with sessions and duration before you start."),
      el("list", { icon: "check-circle", items: [
        { text: T("باقة 10 جلسات تتقسّط على 3 شهور", "A 10-session package over 3 monthly instalments") },
        { text: T("تمارين للبيت متصوّرة ومكتوبة", "Home exercises, filmed and written") },
      ] }),
      p("الأسعار أمثلة وبتتأكد عند الحجز · العرض لآخر الشهر", "Prices are examples, confirmed when you book · until the end of the month", d({ fs: "sm" })),
      waFirst("احجز التقييم على واتساب", "Book on WhatsApp"),
    ], d({ gap: 5, valign: "center" }, undefined, { gap: 4 }, { anim: "fade-up" })),
    col([leadForm(["احجز جلسة التقييم", "Book the assessment"])], d({ valign: "center" })),
  ], d({ gap: 10, valign: "center" }, undefined, { gap: 7 })),
]);
export const phyProgramme = sec({ anchor: "programme", surface: "sunken" }, d({ pad: "normal" }), [
  row("7-5", [
    col([
      eyebrow("البرنامج", "The programme"),
      h("h2", "من أول تقييم {accent:لحد} آخر جلسة.", "From the first assessment {accent:to} the last session."),
      el("list", { ordered: true, items: [
        { text: T("التقييم: الألم، الحركة، والأشعة لو موجودة (45 دقيقة)", "Assessment: pain, movement and any scans (45 minutes)") },
        { text: T("الخطة: عدد الجلسات والمدة والتكلفة مكتوبين", "The plan: sessions, duration and cost in writing") },
        { text: T("الجلسات: علاج يدوي وتمارين وأجهزة حسب الحالة (45–60 دقيقة)", "Sessions: manual therapy, exercise and devices as needed (45–60 minutes)") },
        { text: T("المتابعة: إعادة تقييم كل 5 جلسات وتمارين للبيت", "Review: reassessment every 5 sessions, home exercises") },
      ] }, cls(["hairline-list"])),
    ], d({ gap: 5, valign: "center" })),
    col([pic("oaJaBFVMUQ4", { ar: "4:5", mask: "blob", phoneAr: "4:3", plate: "rings" })]),
  ], d({ gap: 11, valign: "center" }, undefined, { gap: 6 })),
]);
export const phyReviews = sec({ anchor: "reviews" }, d({ pad: "normal" }), [
  stackHead(["من المرضى", "From patients"], ["خطوة {accent:صغيرة} كل أسبوع.", "A {accent:small} step every week."], ["منشور بموافقة أصحابه، من غير تعديل.", "Published with consent, unedited."]),
  row("1", [col([el("testimonials", { variant: "cards", items: [
    { text: T("الأخصائي شرحلي سبب الألم قبل أي جلسة، وكتبلي تمارين أعملها في البيت.", "The specialist explained the cause of the pain before any session and wrote me exercises for home."), name: "كريم ح.", consented: true },
    { text: T("بعد عملية الركبة كنت خايفة أتحرك. البرنامج كان واضح وكل أسبوع فيه خطوة جديدة.", "After knee surgery I was afraid to move. The programme was clear, with a new step each week."), name: "سلوى ع.", consented: true },
    { text: T("المواعيد مظبوطة والمكان واسع ونضيف، والتقسيط ساعدني أكمّل الجلسات.", "On-time appointments, a spacious clean place, and instalments helped me finish the sessions."), name: "طارق م.", consented: true },
  ] })])], d({ mt: 8 }, undefined, { mt: 6 })),
]);
export const phyFaq = sec({ anchor: "faq" }, d({ pad: "normal", rule: "top" }), [row("1", [col([el("faq", { title: T("أسئلة عن الجلسات", "About the sessions"), items: [
  qa(["محتاج تحويل من دكتور؟", "Do I need a referral?"], ["مش لازم. لو معاك أشعة أو تقرير هاته، ولو الحالة محتاجة دكتور عظام هنقولك.", "No. Bring any scans or reports; if you need an orthopaedic doctor we will tell you."]),
  qa(["كام جلسة هحتاج؟", "How many sessions?"], ["ده بيتحدد في التقييم حسب الحالة، وبيتكتبلك في الخطة. مفيش رقم ثابت لكل الناس.", "It is set at the assessment for your case and written in the plan. There is no fixed number."]),
  qa(["الجلسة بتوجع؟", "Do sessions hurt?"], ["ممكن تحس بشد أو تعب خفيف بعد التمارين. قول للأخصائي وهو بيظبط الشدة.", "You may feel some stretch or mild tiredness after exercise. Tell the specialist and the intensity is adjusted."]),
  qa(["التقسيط إزاي؟", "How do instalments work?"], ["باقة الجلسات ممكن تتقسّط على 3 شهور. اسألنا على واتساب عن الشروط.", "Session packages can be split over 3 months. Ask us on WhatsApp for the terms."]),
  qa(["ألبس إيه؟", "What should I wear?"], ["هدوم مريحة تسمح بالحركة، وكوتشي.", "Comfortable clothes you can move in, and trainers."]),
] })])])]);

export const landingPhysio = landing({
  key: "p_warm_physio_assessment", slug: "physio-assessment",
  name: ["هبوط — جلسة تقييم علاج طبيعي", "Landing — physiotherapy assessment"],
  description: ["لإعلانات العلاج الطبيعي: سعر التقييم وباقة بالتقسيط فوق، واتساب أولًا، فورم قصير، البرنامج خطوة بخطوة، الأخصائي، آراء.", "For physiotherapy ads: assessment price and a package in instalments above the fold, WhatsApp first, a short form, the programme, the specialist, reviews."],
  title: ["جلسة تقييم علاج طبيعي", "Physiotherapy assessment"],
  sections: [phyHero, phyProgramme, phyReviews, doctorsSpotlight, phyFaq, contact, cta],
});

export const LANDINGS = [landingPediatrics, landingPhysio];
