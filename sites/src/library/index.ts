// Ready section designs (spec 025, «مكتبة السكاشن»): complete v2 sections the editor inserts from the template picker
// (with fresh ids) and the AI may take as a starting point. Every entry passes validateSite; texts are ar + en; no
// pictures are required (backgrounds are theme gradients until the owner picks a photo); clinic data comes from
// widgets, so an entry fits any clinic. `vertical` null = any clinic.

import type { I18n } from "../types.ts";
import type { Node } from "../catalog.ts";
import { bgPic, bookBtns, btn, col, d, el, eyebrow, GRAD, h, head, lead, p, pic, row, sec, T, withIds } from "./dsl.ts";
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
  /** Style family (library refresh): clean / minimal, bold / colourful or soft / rounded; filterable in the editor. */
  family: Family;
}

export type Family = "clean" | "bold" | "soft";
/** The three style families, in the editor's filter order. */
export const FAMILIES: Record<Family, I18n> = {
  clean: T("نظيف وبسيط", "Clean & minimal"),
  bold: T("جريء وملوّن", "Bold & colourful"),
  soft: T("ناعم ومدوّر", "Soft & rounded"),
};
/** Every design's family (a test keeps each family at least a quarter of the library). */
export const FAMILY_OF: Record<string, Family> = {
  hero_gradient: "bold", hero_split_stats: "clean", hero_image_overlay: "bold", services_cards: "clean", doctors_grid: "soft",
  stats_band: "bold", offer_countdown: "soft", testimonials_cards: "clean", before_after_pairs: "clean", faq_split: "clean",
  contact_map: "clean", cta_band: "soft", features_icons: "soft", specialties_chips: "soft", booking_split: "bold", code_full: "clean",
  hero_image_end: "clean", hero_image_start: "soft", hero_video: "bold", hero_center_form: "soft", hero_doctor: "bold",
  services_prices: "clean", services_tabs: "soft", services_featured: "bold", doctors_carousel: "bold", doctor_spotlight: "soft",
  stats_cards: "soft", insurance_logos: "clean", certificates: "soft", offer_band_countdown: "bold", price_table: "clean",
  package_compare: "bold", testimonials_wall: "soft", before_after_slider: "bold", review_stars: "clean", faq_centered: "soft",
  steps_process: "bold", steps_timeline: "soft", contact_map_hours: "clean", contact_whatsapp_band: "soft", cta_centered: "bold",
  cta_split_card: "clean", pediatrics_welcome: "soft", derma_treatments: "soft", dental_smile: "bold", physio_conditions: "clean",
  header_cta: "clean", header_dark: "bold", footer_columns: "bold", footer_minimal: "soft",
};

const E: [string, I18n, string, string | null, Item][] = [
  // ------------------------------------------------------------------ heroes
  // bold: one centred statement on the brand gradient, a soft glow, very large type.
  ["hero_gradient", T("هيرو متدرّج في المنتصف", "Centred gradient hero"), "hero", null,
    sec({ anchor: "top", tone: "dark" }, { cls: ["glow"], ...d({ pt: 12, pb: 12, bg: GRAD("primary", "accent", 140), align: "center" }, undefined, { pt: 9, pb: 9 }) }, [
      row("1", [col([
        eyebrow("{clinic}", "{clinic}", "light"),
        h("h1", "رعاية تطمّنك من أول زيارة", "Care that puts you at ease from the first visit", d({ maxw: 860, fs: "5xl" }, undefined, { fs: "3xl" })),
        p("أطباء متخصصين، مواعيد مظبوطة، وشرح واضح لكل خطوة. احجز في دقيقة واحنا نأكد معاك.",
          "Specialist doctors, punctual visits and a clear explanation of every step. Book in a minute and we confirm.", d({ fs: "xl", maxw: 640, color: "white" })),
        el("buttons", { items: [{ label: T("احجز موعدك", "Book a visit"), link: "@book", variant: "white", size: "lg" }, { link: "@whatsapp", variant: "outline", size: "lg" }], fallback: true }, d({ mt: 4 })),
      ], d({ gap: 5 }))]),
    ])],
  // clean: white with a faint grid, text at the start, the clinic's numbers in a raised card.
  ["hero_split_stats", T("هيرو بعمودين وأرقام العيادة", "Split hero with clinic numbers"), "hero", null,
    sec({ anchor: "top" }, { cls: ["grid"], ...d({ pt: 11, pb: 11 }, undefined, { pt: 8, pb: 8 }) }, [
      row("3-1", [
        col([eyebrow("مرحبًا بك في {clinic}", "Welcome to {clinic}"),
          h("h1", "صحتك أولويتنا، ومواعيدك في إيدك", "Your health first, your time respected", d({ fs: "5xl" }, undefined, { fs: "3xl" })),
          lead("اختار الدكتور واليوم المناسب، وهنكلمك نأكد الميعاد. من غير طوابير ولا انتظار طويل.",
            "Pick a doctor and a day that suits you and we call to confirm. No queues, no long waits."),
          bookBtns("احجز الآن", "Book now", "@call"),
          el("list", { icon: "check", items: [{ text: T("أطباء استشاريين", "Consultant doctors") }, { text: T("أسعار واضحة قبل أي خطوة", "Clear prices before any step") }, { text: T("متابعة بعد الزيارة", "Follow-up after your visit") }] }, d({ mt: 3 })),
        ], d({ valign: "center", gap: 5 })),
        col([el("stats", { logo: true, card: false, animate: true, items: [{ kind: "doctors" }, { kind: "services" }, { kind: "specialties" }] })],
          { cls: ["raised"], ...d({ valign: "center", pt: 7, pb: 7, ps: 6, pe: 6, r: "xl", bg: { color: "surface" } }) }),
      ], d({ gap: 9, valign: "center" }, d({ stack: true }).desktop)),
    ])],
  // bold: a full-width picture under a dark overlay, text at the start.
  ["hero_image_overlay", T("هيرو بصورة خلفية", "Hero on a background picture"), "hero", null,
    sec({ anchor: "top", tone: "dark", width: "wide" }, d({ pt: 12, pb: 12, minvh: 72, valign: "center", bg: bgPic("hero_wide", "#0b1f2a", 58) }, undefined, { minvh: 0, pt: 9, pb: 9 }), [
      row("2-1", [
        col([eyebrow("{clinic}", "{clinic}", "light"), h("h1", "ابتسامة أجمل… بخطة واضحة", "A brighter smile, with a clear plan", d({ fs: "5xl" }, undefined, { fs: "3xl" })),
          p("كشف شامل، خطة علاج مكتوبة، وتكلفة معروفة قبل ما نبدأ.",
            "A full check-up, a written plan and a known cost before we start.", d({ fs: "xl", maxw: 600 })),
          el("buttons", { items: [btn("احجز كشفك", "Book a check-up", "@book", "white"), { link: "@whatsapp", variant: "outline", size: "lg" }], fallback: true }),
        ], d({ gap: 5 })),
        col([], undefined),
      ]),
    ])],
  // ------------------------------------------------------------------ clinic data
  // clean: the heading at the start with its note at the end, services below.
  ["services_cards", T("الخدمات في كروت", "Services in cards"), "services", null,
    sec({ anchor: "services", menu: T("الخدمات", "Services") }, d({ pt: 10, pb: 10 }), [
      row("1-1", [
        col([eyebrow("خدماتنا", "Our services"), h("h2", "كل اللي تحتاجه في مكان واحد", "Everything you need in one place", d({ fs: "4xl" }, undefined, { fs: "3xl" }))], d({ gap: 4 })),
        col([p("الأسعار المعروضة تقريبية وبتتأكد بعد الكشف.", "Prices shown are a guide and confirmed after the check-up.", d({ color: "muted", fs: "lg" }))], d({ valign: "end" })),
      ], d({ gap: 7, valign: "end" })),
      row("1", [col([el("services", { items: "all", group_by_specialty: true })])], d({ pt: 4 })),
    ])],
  // soft: a tinted band with a dot pattern and the team in the middle.
  ["doctors_grid", T("فريق الأطباء", "Doctors grid"), "doctors", null,
    sec({ anchor: "doctors", menu: T("الأطباء", "Doctors") }, { cls: ["dots"], ...d({ pt: 10, pb: 10, bg: { color: "soft" } }) }, [
      row("1", [head(["فريقنا", "Our team"], ["أطباء بتثق فيهم", "Doctors you can trust"], ["استشاريين وأخصائيين بيشرحولك كل خطوة بهدوء.", "Consultants and specialists who explain every step calmly."])]),
      row("1", [col([el("doctors", { items: "all" })])]),
      row("1", [col([el("buttons", { items: [btn("احجز مع دكتورك", "Book with your doctor", "@book")], fallback: true }, { cls: ["pill"] })], d({ align: "center" }))]),
    ])],
  // bold: a solid accent band, four big numbers.
  ["stats_band", T("شريط الأرقام", "Numbers band"), "stats", null,
    sec({ tone: "dark" }, d({ pt: 9, pb: 9, bg: { color: "accent" } }), [
      row("1-1-1-1", [
        col([el("counter", { value: 15, suffix: T("+", "+"), label: T("سنة خبرة", "years of experience"), animate: true })], d({ align: "center" })),
        col([el("counter", { value: 12000, suffix: T("+", "+"), label: T("زيارة سنويًا", "visits a year"), animate: true })], d({ align: "center" })),
        col([el("stats", { items: [{ kind: "doctors" }], animate: true })], d({ align: "center" })),
        col([el("stats", { items: [{ kind: "services" }], animate: true })], d({ align: "center" })),
      ], d({ gap: 7 })),
    ])],
  // soft: the offer in a raised card on a soft glow.
  ["offer_countdown", T("عرض بعدّ تنازلي", "Offer with countdown"), "offer", null,
    sec({ anchor: "offer", menu: T("العرض", "Offer") }, { cls: ["glow"], ...d({ pt: 10, pb: 10 }) }, [
      row("1", [col([el("offer", {
        title: T("خصم ٢٠٪ على الكشف الأول", "20% off your first visit"),
        body: T("للمرضى الجدد اللي بيحجزوا من الموقع. بنكلمك نأكد الميعاد في مواعيد العمل.", "For new patients who book online. We call to confirm during opening hours."),
        note: T("العرض لفترة محدودة ولا يُجمع مع عروض تانية.", "Limited time; cannot be combined with other offers."),
        until: "2027-12-31", countdown: true,
      })], { cls: ["raised"], ...d({ maxw: 860, r: "xl", bg: { color: "surface" }, pt: 4, pb: 4, ps: 4, pe: 4 }) })]),
    ])],
  // Consent widgets carry their own title: with no consented item yet the whole section stays hidden.
  // clean: white, centred.
  ["testimonials_cards", T("آراء المرضى", "Patient reviews"), "trust", null,
    sec({ anchor: "reviews" }, d({ pt: 10, pb: 10, align: "center" }), [
      row("1", [col([el("icon", { name: "quote", size: 40, shape: "none" }, d({ align: "center" })),
        el("testimonials", { title: T("قالوا عنا", "What patients say"), intro: T("تجارب حقيقية بموافقة أصحابها.", "Real experiences, shared with consent."), items: [] })], d({ gap: 3 }))]),
    ])],
  // clean: pairs on white (each pair needs a recorded consent).
  ["before_after_pairs", T("قبل وبعد", "Before and after"), "trust", "dental",
    sec({ anchor: "results" }, d({ pt: 10, pb: 10, align: "center" }), [
      row("1", [col([el("before_after", { title: T("قبل وبعد", "Before and after"), intro: T("كل صورة منشورة بموافقة مسجّلة من المريض. النتايج بتختلف من شخص للتاني.", "Every picture is published with the patient's recorded consent. Results vary."), pairs: [] })])]),
    ])],
  // clean: two columns split by a line, the questions at the end.
  ["faq_split", T("أسئلة شائعة بعمودين", "FAQ, two columns"), "faq", null,
    sec({ anchor: "faq", menu: T("أسئلة", "FAQ") }, d({ pt: 10, pb: 10 }), [
      row("1-2", [
        col([eyebrow("أسئلة شائعة", "FAQ"), h("h2", "عندك سؤال؟", "Got a question?", d({ fs: "4xl" })),
          p("لو مش لاقي إجابتك هنا، كلمنا أو ابعتلنا على واتساب.", "If your answer is not here, call us or write on WhatsApp.", d({ color: "muted" })),
          el("buttons", { items: [{ link: "@whatsapp", variant: "whatsapp" }], fallback: true })], d({ gap: 4 })),
        col([el("faq", { items: [
          { question: T("محتاج أحجز قبلها؟", "Do I need to book first?"), answer: T("الأفضل تحجز علشان متستناش. ابعت الطلب واحنا نكلمك.", "Booking is best so you do not wait. Send the form and we call you.") },
          { question: T("إزاي أعرف ميعادي؟", "How do I know my time?"), answer: T("بعد ما تبعت الطلب العيادة بتكلمك أو تبعتلك واتساب تأكد اليوم والساعة.", "After you send the request the clinic calls or writes on WhatsApp to confirm.") },
          { question: T("أقدر أغير الميعاد؟", "Can I change my visit?"), answer: T("أكيد، كلمنا قبلها بوقت كافي ونرتبلك ميعاد تاني.", "Yes. Call us early enough and we find another time.") },
          { question: T("أجيب معايا إيه؟", "What should I bring?"), answer: T("البطاقة وأي تحاليل أو أشعة أو أدوية قبل كده لو موجودة.", "Your ID and any previous tests, scans or medicines.") },
        ] })], d({ ps: 7 }, undefined, { ps: 0 })),
      ], d({ gap: 9 })),
    ])],
  // clean: heading at the start, branches with the map, contact buttons.
  ["contact_map", T("تواصل وخريطة", "Contact and map"), "contact", null,
    sec({ anchor: "contact", menu: T("تواصل", "Contact") }, d({ pt: 10, pb: 10 }), [
      row("1-1", [
        col([eyebrow("زورنا", "Visit us"), h("h2", "مواعيدنا وأماكننا", "Our hours and branches", d({ fs: "4xl" }))], d({ gap: 4 })),
        col([el("contact", { call: true, directions: true })], d({ valign: "end", align: "end" }, undefined, { align: "start" })),
      ], d({ valign: "end" })),
      row("1", [col([el("branches", { map: true })])]),
    ])],
  // soft: a rounded tinted card with a picture at the end.
  ["cta_band", T("شريط دعوة للحجز", "Call-to-action band"), "cta", null,
    sec({}, d({ pt: 8, pb: 8 }), [
      row("2-1", [
        col([eyebrow("ميعادك مستنيك", "Your visit is waiting"), h("h2", "جاهز تبدأ؟ احجز ميعادك النهارده", "Ready? Book your visit today", d({ fs: "4xl" })),
          p("دقيقة واحدة وبنكلمك نأكد.", "One minute, and we call to confirm.", d({ fs: "lg", color: "muted" })),
          el("buttons", { items: [btn("احجز الآن", "Book now", "@book"), { link: "@call", variant: "outline", size: "lg" }], fallback: true }, { cls: ["pill"] })], d({ valign: "center", gap: 4, pt: 9, pb: 9, ps: 9 }, undefined, { ps: 6, pe: 6, pt: 7, pb: 0 })),
        col([pic("reception", "4:5", d({ r: "xl" }))], d({ valign: "end", pt: 7, pe: 7 }, undefined, { ps: 6, pe: 6, pb: 6 })),
      ], { cls: ["dots"], ...d({ gap: 7, r: "xl", bg: { color: "soft" } }) }),
    ])],
  // soft: icons in circles, pill cards on a dotted tint.
  ["features_icons", T("مميزات بأيقونات", "Features with icons"), "content", null,
    sec({ anchor: "why" }, d({ pt: 10, pb: 10 }), [
      row("1", [head(["ليه تختارنا", "Why us"], ["تجربة مريحة من أول مكالمة", "A calm experience from the first call"])]),
      row("1-1-1", [
        col([el("icon", { name: "shield", size: 30, shape: "circle" }), h("h3", "تعقيم كامل", "Full sterilisation"), p("أدوات معقمة ومغلّفة لكل مريض.", "Sterile, sealed tools for every patient.", d({ color: "muted" }))],
          { cls: ["lift"], ...d({ align: "center", gap: 3, pt: 8, pb: 8, ps: 6, pe: 6, r: "xl", bg: { color: "soft" } }) }),
        col([el("icon", { name: "clock", size: 30, shape: "circle" }), h("h3", "مواعيد مظبوطة", "On time"), p("بنحترم وقتك ومنأخرش عليك.", "We respect your time.", d({ color: "muted" }))],
          { cls: ["lift"], ...d({ align: "center", gap: 3, pt: 8, pb: 8, ps: 6, pe: 6, r: "xl", bg: { color: "soft" } }) }),
        col([el("icon", { name: "chat", size: 30, shape: "circle" }), h("h3", "شرح بهدوء", "Calm explanations"), p("تفهم حالتك وخطتك قبل أي خطوة.", "You understand your plan before any step.", d({ color: "muted" }))],
          { cls: ["lift"], ...d({ align: "center", gap: 3, pt: 8, pb: 8, ps: 6, pe: 6, r: "xl", bg: { color: "soft" } }) }),
      ], d({ gap: 6 })),
    ])],
  // soft: centred chips on a dotted tint.
  ["specialties_chips", T("التخصصات", "Specialties"), "services", null,
    sec({ anchor: "specialties" }, { cls: ["dots"], ...d({ pt: 9, pb: 9, align: "center", bg: { color: "soft" } }) }, [
      row("1", [col([el("specialties", { title: T("تخصصاتنا", "Our specialties"), intro: T("فريق واحد لكل احتياجاتك.", "One team for all your needs.") })], d({ maxw: 900 }))]),
    ])],
  // bold: the booking form over a colour band at the end.
  ["booking_split", T("حجز أونلاين بعمودين", "Online booking, split"), "contact", null,
    sec({ anchor: "booking", menu: T("احجز", "Book") }, { cls: ["split"], ...d({ pt: 10, pb: 10, bg: { color: "soft" } }) }, [
      row("1-1", [
        col([eyebrow("حجز أونلاين", "Online booking"), h("h2", "احجز في أقل من دقيقة", "Book in under a minute", d({ fs: "4xl" })),
          el("list", { ordered: true, items: [{ text: T("اختار الدكتور", "Pick a doctor") }, { text: T("اختار اليوم والميعاد", "Pick a day and time") }, { text: T("اكتب اسمك ورقمك", "Leave your name and number") }] })], d({ gap: 5, valign: "center" })),
        col([el("booking", { items: "all", consent: "consent.v1", title: T("احجز موعدك", "Book a visit") })],
          { cls: ["raised"], ...d({ pt: 6, pb: 6, ps: 6, pe: 6, r: "xl", bg: { color: "surface" } }, undefined, { ps: 4, pe: 4 }) }),
      ], d({ gap: 9, valign: "center" })),
    ])],
  ["code_full", T("كود مخصص بعرض الصفحة", "Full-width custom code"), "advanced", null,
    sec({ width: "full" }, d({ pt: 0, pb: 0 }), [
      row("1", [col([el("code", { title: T("محتوى مخصص", "Custom content"), html: "<div class=\"box\">Hello</div>", css: ".box{padding:24px;text-align:center;font:16px system-ui}", js: "", height: "auto" })])]),
    ])],
];

/** The library's designs as id-less items (templates compose them; ids are given per page). */
export const LIB_ITEMS: Record<string, Item> = Object.fromEntries(E.map(([key, , , , item]) => [key, item]));

export const LIBRARY_V2: LibraryEntry[] = E.map(([key, name, category, vertical, item], i) => ({
  key, name, category, vertical, family: FAMILY_OF[key] ?? "clean", section: withIds(item, "l" + i.toString(36) + "x"),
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
  key, name, category, vertical, tags, family: FAMILY_OF[key] ?? "clean", section: withIds(item, "m" + i.toString(36) + "x"),
}));

/** Every ready section the editor offers: the first sixteen (with search words) and the Phase C designs. */
export const LIBRARY_ALL: LibraryEntry[] = [...LIBRARY_V2.map((e) => ({ ...e, tags: LIB_TAGS[e.key] ?? [] })), ...LIBRARY_C];
