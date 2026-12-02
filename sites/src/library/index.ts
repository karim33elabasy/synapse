// Ready section designs (spec 025, «مكتبة السكاشن»): complete v2 sections the editor inserts from the template picker
// (with fresh ids) and the AI may take as a starting point. Every entry passes validateSite; texts are ar + en; no
// pictures are required (backgrounds are theme gradients until the owner picks a photo); clinic data comes from
// widgets, so an entry fits any clinic. `vertical` null = any clinic.

import type { I18n } from "../types.ts";
import type { Node } from "../catalog.ts";
import { bookBtns, col, d, el, eyebrow, h, head, lead, p, row, sec, T, withIds } from "./dsl.ts";
import type { Item } from "./dsl.ts";

export interface LibraryEntry {
  key: string;
  name: I18n;
  /** Picker tab: hero, services, doctors, stats, offer, trust, faq, contact, cta, content, advanced. */
  category: string;
  vertical: string | null;
  section: Node;
  /** Search words (Phase C entries; the first sixteen get theirs from LIB_TAGS). */
  tags?: string[];
}

const GRAD = (from: string, to: string, angle = 135) => ({ grad: { from, to, angle } });

const E: [string, I18n, string, string | null, Item][] = [
  // ------------------------------------------------------------------ heroes
  ["hero_gradient", T("هيرو متدرّج في المنتصف", "Centred gradient hero"), "hero", null,
    sec({ anchor: "top", tone: "dark" }, d({ pt: 11, pb: 11, bg: GRAD("primary", "accent"), align: "center" }, undefined, { pt: 9, pb: 9 }), [
      row("1", [col([
        eyebrow("{clinic}", "{clinic}", "light"),
        h("h1", "رعاية تطمّنك من أول زيارة", "Care that puts you at ease from the first visit", d({ maxw: 820 })),
        p("أطباء متخصصين، مواعيد مظبوطة، وشرح واضح لكل خطوة. احجز في دقيقة واحنا نأكد معاك.",
          "Specialist doctors, punctual visits and a clear explanation of every step. Book in a minute and we confirm.", d({ fs: "lg", maxw: 640, color: "white" })),
        el("buttons", { items: [{ label: T("احجز موعدك", "Book a visit"), link: "@book", variant: "white", size: "lg" }, { link: "@whatsapp", variant: "outline", size: "lg" }], fallback: true }, d({ mt: 4 })),
      ], d({ gap: 5 }))]),
    ])],
  ["hero_split_stats", T("هيرو بعمودين وأرقام العيادة", "Split hero with clinic numbers"), "hero", null,
    sec({ anchor: "top" }, d({ pt: 10, pb: 10, bg: GRAD("soft", "bg", 180) }), [
      row("2-1", [
        col([eyebrow("مرحبًا بك في {clinic}", "Welcome to {clinic}"),
          h("h1", "صحتك أولويتنا، ومواعيدك في إيدك", "Your health first, your time respected"),
          lead("اختار الدكتور واليوم المناسب، وهنكلمك نأكد الميعاد. من غير طوابير ولا انتظار طويل.",
            "Pick a doctor and a day that suits you and we call to confirm. No queues, no long waits."),
          bookBtns("احجز الآن", "Book now", "@call"),
          el("list", { icon: "check", items: [{ text: T("أطباء استشاريين", "Consultant doctors") }, { text: T("أسعار واضحة قبل أي خطوة", "Clear prices before any step") }, { text: T("متابعة بعد الزيارة", "Follow-up after your visit") }] }, d({ mt: 4 })),
        ], d({ valign: "center", gap: 5 })),
        col([el("stats", { logo: true, card: true, animate: true, items: [{ kind: "doctors" }, { kind: "services" }, { kind: "specialties" }] })], d({ valign: "center" })),
      ], d({ gap: 9, valign: "center" }, d({ stack: true }).desktop)),
    ])],
  ["hero_image_overlay", T("هيرو بصورة خلفية", "Hero on a background picture"), "hero", null,
    sec({ anchor: "top", tone: "dark", width: "wide" }, d({ pt: 12, pb: 12, minvh: 70, valign: "center", bg: { ...GRAD("primary", "black", 160), overlay: "black", ov: 35 } }, undefined, { minvh: 0, pt: 9, pb: 9 }), [
      row("2-1", [
        col([h("h1", "ابتسامة أجمل… بخطة واضحة", "A brighter smile, with a clear plan"),
          p("كشف شامل، خطة علاج مكتوبة، وتكلفة معروفة قبل ما نبدأ. اختار الصورة اللي تعبّر عن عيادتك كخلفية من المكتبة.",
            "A full check-up, a written plan and a known cost before we start. Pick your own photo as the background.", d({ fs: "lg", maxw: 620 })),
          bookBtns("احجز كشفك", "Book a check-up"),
        ], d({ gap: 5 })),
        col([], undefined),
      ]),
    ])],
  // ------------------------------------------------------------------ clinic data
  ["services_cards", T("الخدمات في كروت", "Services in cards"), "services", null,
    sec({ anchor: "services", menu: T("الخدمات", "Services") }, d({ pt: 10, pb: 10 }), [
      row("1", [head(["خدماتنا", "Our services"], ["كل اللي تحتاجه في مكان واحد", "Everything you need in one place"], ["الأسعار المعروضة تقريبية وبتتأكد بعد الكشف.", "Prices shown are a guide and confirmed after the check-up."])]),
      row("1", [col([el("services", { items: "all", group_by_specialty: true })])]),
    ])],
  ["doctors_grid", T("فريق الأطباء", "Doctors grid"), "doctors", null,
    sec({ anchor: "doctors", menu: T("الأطباء", "Doctors") }, d({ pt: 10, pb: 10, bg: { color: "soft" } }), [
      row("1", [head(["فريقنا", "Our team"], ["أطباء بتثق فيهم", "Doctors you can trust"])]),
      row("1", [col([el("doctors", { items: "all" })])]),
      row("1", [col([bookBtns("احجز مع دكتورك", "Book with your doctor", "@call")], d({ align: "center" }))]),
    ])],
  ["stats_band", T("شريط الأرقام", "Numbers band"), "stats", null,
    sec({ tone: "dark" }, d({ pt: 9, pb: 9, bg: GRAD("primary", "accent", 90) }), [
      row("1-1-1-1", [
        col([el("counter", { value: 15, suffix: T("+", "+"), label: T("سنة خبرة", "years of experience"), animate: true })], d({ align: "center" })),
        col([el("counter", { value: 12000, suffix: T("+", "+"), label: T("زيارة سنويًا", "visits a year"), animate: true })], d({ align: "center" })),
        col([el("stats", { items: [{ kind: "doctors" }], animate: true })], d({ align: "center" })),
        col([el("stats", { items: [{ kind: "services" }], animate: true })], d({ align: "center" })),
      ]),
    ])],
  ["offer_countdown", T("عرض بعدّ تنازلي", "Offer with countdown"), "offer", null,
    sec({ anchor: "offer", menu: T("العرض", "Offer") }, d({ pt: 10, pb: 10 }), [
      row("1", [col([el("offer", {
        title: T("خصم ٢٠٪ على الكشف الأول", "20% off your first visit"),
        body: T("للمرضى الجدد اللي بيحجزوا من الموقع. بنكلمك نأكد الميعاد في مواعيد العمل.", "For new patients who book online. We call to confirm during opening hours."),
        note: T("العرض لفترة محدودة ولا يُجمع مع عروض تانية.", "Limited time; cannot be combined with other offers."),
        until: "2027-12-31", countdown: true,
      })])]),
    ])],
  // Consent widgets carry their own title: with no consented item yet the whole section stays hidden.
  ["testimonials_cards", T("آراء المرضى", "Patient reviews"), "trust", null,
    sec({ anchor: "reviews" }, d({ pt: 10, pb: 10, bg: { color: "soft" }, align: "center" }), [
      row("1", [col([el("testimonials", { title: T("قالوا عنا", "What patients say"), intro: T("تجارب حقيقية بموافقة أصحابها.", "Real experiences, shared with consent."), items: [] })])]),
    ])],
  ["before_after_pairs", T("قبل وبعد", "Before and after"), "trust", "dental",
    sec({ anchor: "results" }, d({ pt: 10, pb: 10, align: "center" }), [
      row("1", [col([el("before_after", { title: T("قبل وبعد", "Before and after"), intro: T("كل صورة منشورة بموافقة مسجّلة من المريض.", "Every picture is published with the patient's recorded consent."), pairs: [] })])]),
    ])],
  ["faq_split", T("أسئلة شائعة بعمودين", "FAQ, two columns"), "faq", null,
    sec({ anchor: "faq", menu: T("أسئلة", "FAQ") }, d({ pt: 10, pb: 10 }), [
      row("1-2", [
        col([eyebrow("أسئلة شائعة", "FAQ"), h("h2", "عندك سؤال؟", "Got a question?"),
          p("لو مش لاقي إجابتك هنا، كلمنا أو ابعتلنا على واتساب.", "If your answer is not here, call us or write on WhatsApp."),
          el("buttons", { items: [{ link: "@whatsapp", variant: "whatsapp" }], fallback: true })], d({ gap: 4 })),
        col([el("faq", { items: [
          { question: T("محتاج أحجز قبلها؟", "Do I need to book first?"), answer: T("الأفضل تحجز علشان متستناش. ابعت الطلب واحنا نكلمك.", "Booking is best so you do not wait. Send the form and we call you.") },
          { question: T("إزاي أعرف ميعادي؟", "How do I know my time?"), answer: T("بعد ما تبعت الطلب العيادة بتكلمك أو تبعتلك واتساب تأكد اليوم والساعة.", "After you send the request the clinic calls or writes on WhatsApp to confirm.") },
          { question: T("أقدر أغير الميعاد؟", "Can I change my visit?"), answer: T("أكيد، كلمنا قبلها بوقت كافي ونرتبلك ميعاد تاني.", "Yes. Call us early enough and we find another time.") },
          { question: T("أجيب معايا إيه؟", "What should I bring?"), answer: T("البطاقة وأي تحاليل أو أشعة أو أدوية قبل كده لو موجودة.", "Your ID and any previous tests, scans or medicines.") },
        ] })]),
      ], d({ gap: 9 })),
    ])],
  ["contact_map", T("تواصل وخريطة", "Contact and map"), "contact", null,
    sec({ anchor: "contact", menu: T("تواصل", "Contact") }, d({ pt: 10, pb: 10, bg: { color: "soft" } }), [
      row("1", [head(["زورنا", "Visit us"], ["مواعيدنا وأماكننا", "Our hours and branches"])]),
      row("1", [col([el("branches", { map: true })])]),
      row("1", [col([el("contact", { call: true, directions: true })])]),
    ])],
  ["cta_band", T("شريط دعوة للحجز", "Call-to-action band"), "cta", null,
    sec({}, d({ pt: 8, pb: 8 }), [
      row("2-1", [
        col([h("h2", "جاهز تبدأ؟ احجز ميعادك النهارده", "Ready? Book your visit today", d({ color: "white" })),
          p("دقيقة واحدة وبنكلمك نأكد.", "One minute, and we call to confirm.", d({ color: "white", fs: "lg" }))], d({ valign: "center" })),
        col([el("buttons", { items: [{ label: T("احجز الآن", "Book now"), link: "@book", variant: "white", size: "lg" }, { link: "@call", variant: "outline", size: "lg" }], fallback: true })], d({ valign: "center", align: "end" }, undefined, { align: "start" })),
      ], d({ pt: 8, pb: 8, ps: 9, pe: 9, r: "xl", bg: GRAD("primary", "accent"), sh: "lg" }, undefined, { ps: 6, pe: 6 })),
    ])],
  ["features_icons", T("مميزات بأيقونات", "Features with icons"), "content", null,
    sec({ anchor: "why" }, d({ pt: 10, pb: 10 }), [
      row("1", [head(["ليه تختارنا", "Why us"], ["تجربة مريحة من أول مكالمة", "A calm experience from the first call"])]),
      row("1-1-1", [
        col([el("card", { icon: "shield", title: T("تعقيم كامل", "Full sterilisation"), text: T("أدوات معقمة ومغلّفة لكل مريض.", "Sterile, sealed tools for every patient.") })], { cls: ["lift"] }),
        col([el("card", { icon: "clock", title: T("مواعيد مظبوطة", "On time"), text: T("بنحترم وقتك ومنأخرش عليك.", "We respect your time.") })], { cls: ["lift"] }),
        col([el("card", { icon: "chat", title: T("شرح بهدوء", "Calm explanations"), text: T("تفهم حالتك وخطتك قبل أي خطوة.", "You understand your plan before any step.") })], { cls: ["lift"] }),
      ]),
    ])],
  ["specialties_chips", T("التخصصات", "Specialties"), "services", null,
    sec({ anchor: "specialties" }, d({ pt: 9, pb: 9, align: "center" }), [
      row("1", [col([el("specialties", { title: T("تخصصاتنا", "Our specialties"), intro: T("فريق واحد لكل احتياجاتك.", "One team for all your needs.") })])]),
    ])],
  ["booking_split", T("حجز أونلاين بعمودين", "Online booking, split"), "contact", null,
    sec({ anchor: "booking", menu: T("احجز", "Book") }, d({ pt: 10, pb: 10, bg: GRAD("soft", "bg", 180) }), [
      row("1-2", [
        col([eyebrow("حجز أونلاين", "Online booking"), h("h2", "احجز في أقل من دقيقة", "Book in under a minute"),
          el("list", { ordered: true, items: [{ text: T("اختار الدكتور", "Pick a doctor") }, { text: T("اختار اليوم والميعاد", "Pick a day and time") }, { text: T("اكتب اسمك ورقمك", "Leave your name and number") }] })], d({ gap: 5, valign: "center" })),
        col([el("booking", { items: "all", consent: "consent.v1", title: T("احجز موعدك", "Book a visit") })]),
      ], d({ gap: 9 })),
    ])],
  ["code_full", T("كود مخصص بعرض الصفحة", "Full-width custom code"), "advanced", null,
    sec({ width: "full" }, d({ pt: 0, pb: 0 }), [
      row("1", [col([el("code", { title: T("محتوى مخصص", "Custom content"), html: "<div class=\"box\">Hello</div>", css: ".box{padding:24px;text-align:center;font:16px system-ui}", js: "", height: "auto" })])]),
    ])],
];

/** The library's designs as id-less items (templates compose them; ids are given per page). */
export const LIB_ITEMS: Record<string, Item> = Object.fromEntries(E.map(([key, , , , item]) => [key, item]));

export const LIBRARY_V2: LibraryEntry[] = E.map(([key, name, category, vertical, item], i) => ({
  key, name, category, vertical, section: withIds(item, "l" + i.toString(36) + "x"),
}));

// Phase C (T203): thirty more designs by purpose and vertical (more.ts), and search words for the first sixteen.
import { MORE } from "./more.ts";

export const LIB_TAGS: Record<string, string[]> = {
  hero_gradient: ["هيرو", "hero", "متدرج", "gradient"], hero_split_stats: ["هيرو", "hero", "أرقام", "stats"],
  hero_image_overlay: ["هيرو", "hero", "صورة", "خلفية", "background"], services_cards: ["خدمات", "services", "كروت"],
  doctors_grid: ["أطباء", "doctors", "فريق", "team"], stats_band: ["أرقام", "stats", "عداد"], offer_countdown: ["عرض", "offer", "خصم"],
  testimonials_cards: ["آراء", "reviews"], before_after_pairs: ["قبل وبعد", "before after", "أسنان"], faq_split: ["أسئلة", "faq"],
  contact_map: ["تواصل", "contact", "خريطة", "map"], cta_band: ["حجز", "cta"], features_icons: ["مميزات", "features", "ليه"],
  specialties_chips: ["تخصصات", "specialties"], booking_split: ["حجز", "booking", "أونلاين"], code_full: ["كود", "code", "html"],
};

/** Phase C entries (seeded by migration 20270403010100, generated by build_sql.ts `generatedSqlC`). */
export const LIBRARY_C: LibraryEntry[] = MORE.map(([key, name, category, vertical, tags, item], i) => ({
  key, name, category, vertical, tags, section: withIds(item, "m" + i.toString(36) + "x"),
}));

/** Every ready section the editor offers: the first sixteen (with search words) and the Phase C designs. */
export const LIBRARY_ALL: LibraryEntry[] = [...LIBRARY_V2.map((e) => ({ ...e, tags: LIB_TAGS[e.key] ?? [] })), ...LIBRARY_C];
