// More ready sections (spec 025 Phase C, T203): 30 designs grouped by purpose (`category`) and vertical, with search
// words (`tags`). Same rules as the first sixteen (index.ts): every entry passes validateSite, texts are ar + en, no
// pictures are needed (an empty picture slot shows "drop a picture here" in the editor and nothing on the site), clinic
// data comes from widgets, testimonials / before-after stay hidden until the owner records consent, prices in cards are
// examples the owner replaces. Header / footer designs replace the site's global header / footer.

import type { I18n } from "../types.ts";
import { bookBtns, col, d, el, eyebrow, h, head, lead, p, row, sec, T } from "./dsl.ts";
import type { Item } from "./dsl.ts";

const GRAD = (from: string, to: string, angle = 135) => ({ grad: { from, to, angle } });
/** A card with an icon: title and text as [Arabic, English]. */
const card = (icon: string, title: [string, string], text: [string, string], style?: Parameters<typeof col>[1]) =>
  el("card", { icon, title: T(title[0], title[1]), text: T(text[0], text[1]) }, style);
const check = (...items: [string, string][]) => el("list", { icon: "check", items: items.map(([a, e]) => ({ text: T(a, e) })) });
const pic = (ratio = "4:3") => el("image", { decorative: true, ratio, fit: "cover" }, d({ r: "xl", sh: "lg" }));
const stars = (n = 5) => row("1", [col(Array.from({ length: n }, () => el("icon", { name: "star", size: 22 })), d({ align: "center", gap: 1 }))], d({ gap: 0 }));
const btn = (ar: string, en: string, link: string, variant = "primary", size = "lg") => ({ label: T(ar, en), link, variant, size });

/** [key, name, category, vertical, tags, item] */
export const MORE: [string, I18n, string, string | null, string[], Item][] = [
  // ------------------------------------------------------------------ heroes
  ["hero_image_end", T("هيرو بصورة على الجنب", "Hero with a picture beside"), "hero", null, ["صورة", "image", "split", "عمودين"],
    sec({ anchor: "top" }, d({ pt: 10, pb: 10 }, undefined, { pt: 8, pb: 8 }), [
      row("1-1", [
        col([eyebrow("{clinic}", "{clinic}"),
          h("h1", "رعاية متخصصة قريبة منك", "Specialist care close to you", d({ fs: "4xl" }, undefined, { fs: "3xl" })),
          lead("كشف دقيق، خطة علاج واضحة، ومتابعة بعد الزيارة. احجز أونلاين واحنا نأكد معاك.", "A careful check-up, a clear plan and follow-up after your visit. Book online and we confirm."),
          bookBtns(), check(["مواعيد مسبقة من غير انتظار", "Appointments, no waiting"], ["أسعار واضحة قبل أي خطوة", "Clear prices before any step"])], d({ gap: 5, valign: "center" })),
        col([pic("4:5")], d({ valign: "center" })),
      ], d({ gap: 9, valign: "center" }, undefined, { reverse: true })),
    ])],
  ["hero_image_start", T("هيرو بصورة في البداية وشريط ثقة", "Picture-first hero with trust strip"), "hero", null, ["صورة", "image", "ثقة"],
    sec({ anchor: "top" }, d({ pt: 10, pb: 9, bg: GRAD("soft", "bg", 180) }), [
      row("1-1", [
        col([pic("1:1")], d({ valign: "center" })),
        col([h("h1", "ابتسامتك… مسؤوليتنا", "Your smile is our job"),
          p("فريق {clinic} بيستقبلك بخطة مكتوبة وتكلفة معروفة، وبيتابع معاك لحد ما تخلص.", "The {clinic} team gives you a written plan and a known cost, and follows up until you are done.", d({ fs: "lg", color: "muted" })),
          bookBtns("احجز كشف", "Book a check-up", "@call"),
          el("stats", { items: [{ kind: "doctors" }, { kind: "services" }], animate: true })], d({ gap: 5, valign: "center" })),
      ], d({ gap: 9, valign: "center" })),
    ])],
  ["hero_video", T("هيرو بفيديو تعريفي", "Hero with an intro video"), "hero", null, ["فيديو", "video", "يوتيوب"],
    sec({ anchor: "top", tone: "dark" }, d({ pt: 10, pb: 10, bg: GRAD("text", "primary", 160) }), [
      row("1-1", [
        col([eyebrow("جولة في العيادة", "A tour of the clinic", "light"), h("h1", "شوف العيادة قبل ما تيجي", "See the clinic before you come", d({ color: "white" })),
          p("دقيقة واحدة تعرّفك على الفريق والأجهزة وطريقة الحجز.", "One minute to meet the team, the equipment and how booking works.", d({ fs: "lg", color: "white" })),
          el("buttons", { items: [btn("احجز موعدك", "Book a visit", "@book", "white"), { link: "@whatsapp", variant: "outline", size: "lg" }], fallback: true })], d({ gap: 5, valign: "center" })),
        col([el("video", { provider: "youtube", ratio: "16:9", title: T("فيديو تعريفي بالعيادة", "Clinic intro video") }, d({ r: "xl", sh: "xl" }))], d({ valign: "center" })),
      ], d({ gap: 9, valign: "center" })),
    ])],
  ["hero_center_form", T("هيرو في المنتصف مع فورم الحجز", "Centred hero with booking form"), "hero", null, ["فورم", "form", "حجز", "landing"],
    sec({ anchor: "top" }, d({ pt: 10, pb: 10, bg: GRAD("primary", "accent", 160) }, undefined, { pt: 8, pb: 8 }), [
      row("1", [col([h("h1", "احجز كشفك في أقل من دقيقة", "Book your visit in under a minute", d({ color: "white", align: "center" })),
        p("سيب اسمك ورقمك واحنا نكلمك نأكد الميعاد.", "Leave your name and number and we call to confirm.", d({ color: "white", fs: "lg", align: "center" }))], d({ maxw: 760, align: "center", gap: 4 }))]),
      row("1", [col([el("form", { title: T("طلب حجز", "Booking request"), ask_doctor: true, ask_day: true, consent: "consent.v1" })],
        d({ maxw: 620, pt: 7, pb: 7, ps: 7, pe: 7, r: "xl", sh: "xl", bg: { color: "surface" } }, undefined, { ps: 5, pe: 5 }))], d({ mt: 7 })),
    ])],
  ["hero_doctor", T("هيرو مع صورة الدكتور", "Hero with the doctor's portrait"), "hero", null, ["دكتور", "doctor", "portrait", "بورتريه"],
    sec({ anchor: "top" }, d({ pt: 10, pb: 10 }), [
      row("2-1", [
        col([eyebrow("استشاري", "Consultant"), h("h1", "خبرة تطمّنك، ومعاملة تحترمك", "Experience you trust, care that respects you"),
          lead("هتقابل الدكتور بنفسه، يسمعك ويشرحلك كل الخيارات بهدوء قبل أي قرار.", "You see the doctor in person, who listens and explains every option calmly before any decision."),
          bookBtns("احجز مع الدكتور", "Book with the doctor"),
          el("doctor", { button: false }, d({ mt: 4 }))], d({ gap: 5, valign: "center" })),
        col([pic("3:4")], d({ valign: "center" })),
      ], d({ gap: 9, valign: "center" })),
    ])],
  // ------------------------------------------------------------------ services
  ["services_prices", T("قائمة خدمات بالأسعار", "Services list with prices"), "services", null, ["أسعار", "prices", "قائمة"],
    sec({ anchor: "prices", menu: T("الأسعار", "Prices") }, d({ pt: 10, pb: 10, bg: { color: "soft" } }), [
      row("1", [head(["الأسعار", "Prices"], ["أسعار واضحة من الأول", "Clear prices from the start"], ["الأسعار من بيانات العيادة وبتتأكد بعد الكشف.", "Prices come from the clinic's data and are confirmed after the check-up."])]),
      row("1", [col([el("services", { items: "all", group_by_specialty: false })], d({ maxw: 900 }))]),
    ])],
  ["services_tabs", T("خدمات في تابات حسب التخصص", "Services in tabs by specialty"), "services", null, ["تابات", "tabs", "تخصص"],
    sec({ anchor: "services", menu: T("الخدمات", "Services") }, d({ pt: 10, pb: 10 }), [
      row("1", [head(["خدماتنا", "Our services"], ["اختار التخصص", "Pick a specialty"])]),
      row("1", [col([el("tabs", { items: [
        { label: T("كشف واستشارة", "Check-up"), body: T("كشف شامل وشرح للحالة وخطة مكتوبة.\n- قياس العلامات الحيوية\n- مراجعة التحاليل السابقة\n- خطة علاج واضحة", "A full check-up, an explanation and a written plan.\n- Vital signs\n- Review of previous tests\n- A clear plan") },
        { label: T("متابعة", "Follow-up"), body: T("زيارات متابعة بمواعيد مسبقة، ورسالة تذكير قبلها بيوم.", "Follow-up visits by appointment, with a reminder the day before.") },
        { label: T("إجراءات", "Procedures"), body: T("إجراءات بسيطة في العيادة بعد شرح كامل وموافقتك.", "Simple in-clinic procedures after a full explanation and your consent.") },
      ] })], d({ maxw: 900 }))]),
    ])],
  ["services_featured", T("خدمة مميزة بالتفصيل", "Featured service"), "services", null, ["مميزة", "featured", "خدمة"],
    sec({ anchor: "featured" }, d({ pt: 10, pb: 10 }), [
      row("1-1", [
        col([pic("4:3")], d({ valign: "center" })),
        col([eyebrow("الأكثر طلبًا", "Most requested"), h("h2", "جلسة واحدة… فرق واضح", "One session, a clear difference"),
          p("اشرح هنا الخدمة اللي بتميز عيادتك: بتتعمل إزاي، بتاخد قد إيه، ومين يناسبه.", "Describe the service your clinic is known for: how it is done, how long it takes and who it suits.", d({ color: "muted" })),
          check(["بإشراف استشاري", "Under a consultant"], ["مواد معتمدة", "Approved materials"], ["متابعة بعد الجلسة", "Follow-up after the session"]),
          el("buttons", { items: [btn("احجز الخدمة", "Book this service", "@book")], fallback: true })], d({ gap: 5, valign: "center" })),
      ], d({ gap: 9, valign: "center" })),
    ])],
  // ------------------------------------------------------------------ doctors
  ["doctors_carousel", T("الأطباء في شريط يتحرك", "Doctors carousel"), "doctors", null, ["كاروسيل", "carousel", "فريق"],
    sec({ anchor: "doctors", menu: T("الأطباء", "Doctors") }, d({ pt: 10, pb: 10 }), [
      row("1", [head(["فريقنا", "Our team"], ["تعرّف على أطبائنا", "Meet our doctors"], ["اسحب لتشوف باقي الفريق.", "Swipe to see the whole team."])]),
      row("1", [col([el("doctors", { items: "all" }, { cls: ["carousel"] })])]),
    ])],
  ["doctor_spotlight", T("دكتور في الواجهة", "Doctor spotlight"), "doctors", null, ["دكتور", "spotlight", "بروفايل"],
    sec({ anchor: "doctor" }, d({ pt: 10, pb: 10, bg: GRAD("soft", "bg", 180) }), [
      row("1-2", [
        col([pic("3:4")], d({ valign: "center" })),
        col([eyebrow("تعرّف على الدكتور", "Meet the doctor"), el("doctor", {}),
          el("quote", { text: T("هدفي إن كل مريض يخرج فاهم حالته ومطمّن على خطته.", "My aim is that every patient leaves understanding their condition and at ease with the plan.") }),
          check(["خبرة في الحالات الدقيقة", "Experience with complex cases"], ["عضو في جمعيات طبية", "Member of medical societies"])], d({ gap: 5, valign: "center" })),
      ], d({ gap: 9, valign: "center" })),
    ])],
  // ------------------------------------------------------------------ trust
  ["stats_cards", T("أرقام في كروت", "Numbers in cards"), "trust", null, ["أرقام", "stats", "counter"],
    sec({}, d({ pt: 9, pb: 9 }), [
      row("1-1-1-1", [
        col([el("counter", { value: 10, suffix: T("+", "+"), label: T("سنين خبرة", "years of experience"), animate: true })], d({ align: "center", pt: 7, pb: 7, r: "lg", bg: { color: "soft" } })),
        col([el("counter", { value: 5000, suffix: T("+", "+"), label: T("مريض اتعالج", "patients treated"), animate: true })], d({ align: "center", pt: 7, pb: 7, r: "lg", bg: { color: "soft" } })),
        col([el("stats", { items: [{ kind: "doctors" }], animate: true })], d({ align: "center", pt: 7, pb: 7, r: "lg", bg: { color: "soft" } })),
        col([el("counter", { value: 98, suffix: T("٪", "%"), label: T("رضا المرضى", "patient satisfaction"), animate: true })], d({ align: "center", pt: 7, pb: 7, r: "lg", bg: { color: "soft" } })),
      ], d({ gap: 5 })),
    ])],
  ["insurance_logos", T("شركات التأمين", "Insurance companies"), "trust", null, ["تأمين", "insurance", "شعارات", "logos"],
    sec({ anchor: "insurance" }, d({ pt: 9, pb: 9, align: "center" }), [
      row("1", [col([el("insurance", { title: T("بنتعامل مع شركات التأمين دي", "We work with these insurers") })])]),
      row("1", [col([el("logos", { items: [], gray: true })])]),
    ])],
  ["certificates", T("شهادات واعتمادات", "Certificates and accreditations"), "trust", null, ["شهادات", "certificates", "اعتماد"],
    sec({ anchor: "certificates" }, d({ pt: 10, pb: 10, bg: { color: "soft" } }), [
      row("1", [head(["اعتماداتنا", "Accreditations"], ["معايير بتطمّنك", "Standards you can rely on"])]),
      row("1-1-1", [
        col([card("award", ["ترخيص وزارة الصحة", "Ministry of Health licence"], ["العيادة مرخصة وبتلتزم بكل اشتراطات التعقيم.", "Licensed, following every sterilisation rule."])], { cls: ["lift"] }),
        col([card("shield", ["مكافحة العدوى", "Infection control"], ["بروتوكول تعقيم معتمد ومراجعة دورية.", "An approved protocol, reviewed regularly."])], { cls: ["lift"] }),
        col([card("stethoscope", ["زمالات وشهادات", "Fellowships"], ["أطباء حاصلين على شهادات وزمالات معترف بيها.", "Doctors with recognised degrees and fellowships."])], { cls: ["lift"] }),
      ], d({ gap: 5 })),
    ])],
  // ------------------------------------------------------------------ offers
  ["offer_band_countdown", T("شريط عرض بعدّاد", "Offer band with countdown"), "offer", null, ["عرض", "offer", "عداد", "countdown"],
    sec({ anchor: "offer", tone: "dark" }, d({ pt: 9, pb: 9, bg: GRAD("accent", "primary", 120) }), [
      row("2-1", [
        col([eyebrow("لفترة محدودة", "Limited time", "light"), h("h2", "خصم على الكشف الأول للمرضى الجدد", "A discount on your first visit", d({ color: "white" })),
          p("احجز قبل انتهاء العرض وهنأكدلك الميعاد على واتساب.", "Book before the offer ends and we confirm on WhatsApp.", d({ color: "white" }))], d({ gap: 4, valign: "center" })),
        col([el("countdown", { until: "2027-12-31T23:59", label: T("العرض بيخلص بعد", "Offer ends in"), ended: T("العرض انتهى", "The offer has ended") }),
          el("buttons", { items: [btn("احجز بالعرض", "Book with the offer", "@book", "white")], fallback: true })], d({ gap: 4, valign: "center", align: "center" })),
      ], d({ gap: 9 })),
    ])],
  ["price_table", T("جدول أسعار باقات", "Price table"), "offer", null, ["أسعار", "باقات", "pricing", "table"],
    sec({ anchor: "packages", menu: T("الباقات", "Packages") }, d({ pt: 10, pb: 10 }), [
      row("1", [head(["الباقات", "Packages"], ["اختار اللي يناسبك", "Pick what suits you"], ["الأسعار أمثلة: عدّلها بأسعار عيادتك.", "Example prices: replace them with your clinic's."])]),
      row("1-1-1", [
        col([h("h3", "أساسي", "Basic"), h("h2", "٥٠٠ ج.م", "EGP 500", d({ color: "primary" })), check(["كشف", "Check-up"], ["خطة علاج", "Treatment plan"]),
          el("button", { label: T("احجز", "Book"), link: "@book", variant: "outline", full: true })], d({ gap: 4, pt: 7, pb: 7, ps: 6, pe: 6, r: "xl", bw: 1, bc: "line" })),
        col([el("badge", { text: T("الأكثر طلبًا", "Most popular"), tone: "primary" }), h("h3", "متكامل", "Complete"), h("h2", "١٢٠٠ ج.م", "EGP 1,200", d({ color: "primary" })),
          check(["كشف", "Check-up"], ["أشعة", "X-ray"], ["جلسة", "One session"]), el("button", { label: T("احجز", "Book"), link: "@book", variant: "primary", full: true })],
          d({ gap: 4, pt: 7, pb: 7, ps: 6, pe: 6, r: "xl", sh: "xl", bw: 2, bc: "primary" })),
        col([h("h3", "متابعة", "Follow-up"), h("h2", "٨٠٠ ج.م", "EGP 800", d({ color: "primary" })), check(["٣ زيارات", "3 visits"], ["رسائل تذكير", "Reminders"]),
          el("button", { label: T("احجز", "Book"), link: "@book", variant: "outline", full: true })], d({ gap: 4, pt: 7, pb: 7, ps: 6, pe: 6, r: "xl", bw: 1, bc: "line" })),
      ], d({ gap: 6, valign: "stretch" })),
    ])],
  ["package_compare", T("مقارنة باقتين", "Two-package comparison"), "offer", null, ["مقارنة", "compare", "باقات"],
    sec({ anchor: "compare" }, d({ pt: 10, pb: 10, bg: { color: "soft" } }), [
      row("1", [head(null, ["قارن واختار", "Compare and choose"])]),
      row("1-1", [
        col([h("h3", "الباقة العادية", "Standard"), el("list", { icon: "check", items: [{ text: T("كشف ومتابعة واحدة", "One check-up and one follow-up") }, { text: T("مواعيد الأيام العادية", "Weekday appointments") }] }),
          el("button", { label: T("اختار العادية", "Choose standard"), link: "@book", variant: "outline" })], d({ gap: 4, pt: 7, pb: 7, ps: 7, pe: 7, r: "xl", bg: { color: "surface" } })),
        col([h("h3", "الباقة المميزة", "Premium"), el("list", { icon: "star", items: [{ text: T("كشف ومتابعتين", "Check-up and two follow-ups") }, { text: T("أولوية في المواعيد", "Priority appointments") }, { text: T("متابعة على واتساب", "WhatsApp follow-up") }] }),
          el("button", { label: T("اختار المميزة", "Choose premium"), link: "@book", variant: "primary" })], d({ gap: 4, pt: 7, pb: 7, ps: 7, pe: 7, r: "xl", sh: "lg", bg: { color: "surface" }, bw: 2, bc: "primary" })),
      ], d({ gap: 6 })),
    ])],
  // ------------------------------------------------------------------ social proof
  ["testimonials_wall", T("حائط آراء المرضى", "Testimonials wall"), "social", null, ["آراء", "reviews", "testimonials"],
    sec({ anchor: "reviews", menu: T("الآراء", "Reviews") }, d({ pt: 10, pb: 10, bg: GRAD("soft", "bg", 180) }), [
      row("1", [col([el("testimonials", { title: T("المرضى بيقولوا إيه", "What patients say"), intro: T("كل رأي منشور بموافقة صاحبه.", "Every review is published with consent."), items: [] }, d({ cols: 3 }))])]),
    ])],
  ["before_after_slider", T("قبل وبعد بشكل مميز", "Before / after showcase"), "social", "derma", ["قبل وبعد", "before after", "نتائج", "تجميل"],
    sec({ anchor: "results", tone: "dark" }, d({ pt: 10, pb: 10, bg: GRAD("text", "primary", 160) }), [
      row("1", [col([el("before_after", { title: T("نتائج حقيقية", "Real results"), intro: T("بموافقة مسجّلة من كل مريض. النتايج بتختلف من شخص للتاني.", "With each patient's recorded consent. Results vary from person to person."), pairs: [] })], d({ align: "center" }))]),
    ])],
  ["review_stars", T("تقييم بالنجوم", "Review stars"), "social", null, ["نجوم", "stars", "تقييم", "rating"],
    sec({}, d({ pt: 9, pb: 9, align: "center" }), [
      stars(),
      row("1", [col([h("h2", "تقييم المرضى على جوجل", "Patients rate us on Google"),
        p("اكتب هنا متوسط تقييمك وعدد التقييمات كما يظهر في صفحة العيادة على جوجل.", "Write your average rating and the number of reviews as shown on your Google page.", d({ color: "muted" })),
        el("buttons", { items: [btn("شوف التقييمات", "See the reviews", "@map", "outline", "md")], fallback: true })], d({ gap: 4, maxw: 640 }))]),
    ])],
  // ------------------------------------------------------------------ FAQ, steps
  ["faq_centered", T("أسئلة شائعة في المنتصف", "Centred FAQ"), "faq", null, ["أسئلة", "faq", "accordion"],
    sec({ anchor: "faq", menu: T("أسئلة", "FAQ") }, d({ pt: 10, pb: 10, bg: { color: "soft" } }), [
      row("1", [head(["أسئلة شائعة", "FAQ"], ["كل اللي محتاج تعرفه", "Everything you need to know"])]),
      row("1", [col([el("accordion", { first_open: true, items: [
        { title: T("بتاخدوا كشف من غير ميعاد؟", "Do you see patients without an appointment?"), body: T("بنفضّل الحجز المسبق علشان متستناش، ولو فيه مكان بنستقبلك.", "We prefer appointments so you do not wait; walk-ins are seen when there is room.") },
        { title: T("الدفع بيكون إزاي؟", "How do I pay?"), body: T("كاش أو كارت في العيادة. اسألنا عن التأمين.", "Cash or card at the clinic. Ask us about insurance.") },
        { title: T("فيه متابعة بعد الزيارة؟", "Is there follow-up?"), body: T("أيوه، بنكلمك أو نبعتلك واتساب نطمن عليك.", "Yes, we call or message you on WhatsApp.") },
        { title: T("أقدر ألغي الميعاد؟", "Can I cancel?"), body: T("أكيد، بلغنا قبلها بيوم لو تقدر.", "Of course; please tell us a day before if you can.") },
      ] })], d({ maxw: 820 }))]),
    ])],
  ["steps_process", T("خطوات زيارتك", "How your visit works"), "steps", null, ["خطوات", "steps", "process", "طريقة"],
    sec({ anchor: "steps" }, d({ pt: 10, pb: 10 }), [
      row("1", [head(["إزاي بنشتغل", "How it works"], ["٣ خطوات بس", "Just three steps"])]),
      row("1-1-1", [
        col([el("badge", { text: T("١", "1"), tone: "primary" }), h("h3", "احجز أونلاين", "Book online"), p("اختار الدكتور واليوم في دقيقة.", "Pick a doctor and a day in a minute.", d({ color: "muted" }))], d({ gap: 3, align: "center" })),
        col([el("badge", { text: T("٢", "2"), tone: "primary" }), h("h3", "نأكد معاك", "We confirm"), p("بنكلمك أو نبعت واتساب بالميعاد.", "We call or message you with the time.", d({ color: "muted" }))], d({ gap: 3, align: "center" })),
        col([el("badge", { text: T("٣", "3"), tone: "primary" }), h("h3", "زيارتك", "Your visit"), p("كشف وشرح وخطة مكتوبة ومتابعة.", "Check-up, explanation, written plan and follow-up.", d({ color: "muted" }))], d({ gap: 3, align: "center" })),
      ], d({ gap: 7 })),
    ])],
  ["steps_timeline", T("خطة العلاج خطوة بخطوة", "Treatment plan, step by step"), "steps", "physio", ["خطة", "timeline", "علاج طبيعي", "جلسات"],
    sec({ anchor: "plan" }, d({ pt: 10, pb: 10, bg: { color: "soft" } }), [
      row("1-2", [
        col([eyebrow("خطة العلاج", "Treatment plan"), h("h2", "من أول تقييم لحد ما ترجع لحركتك", "From the first assessment back to moving freely"),
          p("الجلسات بتتحدد بعد التقييم، وبنراجع التقدم كل أسبوع.", "Sessions are set after the assessment; progress is reviewed weekly.", d({ color: "muted" }))], d({ gap: 4 })),
        col([el("list", { ordered: true, items: [
          { text: T("**تقييم شامل** للحركة والألم", "**A full assessment** of movement and pain") },
          { text: T("**خطة جلسات** مكتوبة بعددها وأهدافها", "**A written plan** with the number of sessions and goals") },
          { text: T("**تمارين في البيت** بفيديوهات بسيطة", "**Home exercises** with short videos") },
          { text: T("**مراجعة أسبوعية** وتعديل الخطة", "**A weekly review** and plan changes") },
        ] })], d({ pt: 7, pb: 7, ps: 7, pe: 7, r: "xl", bg: { color: "surface" }, sh: "md" })),
      ], d({ gap: 9 })),
    ])],
  // ------------------------------------------------------------------ contact
  ["contact_map_hours", T("خريطة ومواعيد وفروع", "Map, hours and branches"), "contact", null, ["خريطة", "map", "مواعيد", "hours", "فروع"],
    sec({ anchor: "contact", menu: T("تواصل", "Contact") }, d({ pt: 10, pb: 10 }), [
      row("1", [head(["زورنا", "Visit us"], ["قريبين منك", "Close to you"])]),
      row("1-1", [
        col([el("hours", { title: T("مواعيد العمل", "Opening hours"), show_map_link: true }), el("contact", { call: true, directions: true })], d({ gap: 5 })),
        col([el("map", { height: 380, zoom: 15 }, d({ r: "xl" }))]),
      ], d({ gap: 7 })),
      row("1", [col([el("branches", { map: false })])], d({ mt: 7 })),
    ])],
  ["contact_whatsapp_band", T("تواصل سريع واتساب واتصال", "Quick contact: WhatsApp and call"), "contact", null, ["واتساب", "whatsapp", "اتصال", "call"],
    sec({ anchor: "quick-contact" }, d({ pt: 9, pb: 9 }), [
      row("1-1", [
        col([el("whatsapp", { title: T("اسألنا على واتساب", "Ask us on WhatsApp"), text: T("بنرد في مواعيد العمل.", "We answer during opening hours.") })], d({ pt: 7, pb: 7, ps: 7, pe: 7, r: "xl", bg: { color: "soft" } })),
        col([h("h3", "أو كلمنا", "Or call us"), el("call", { variant: "primary" }), el("hours", { show_map_link: false })], d({ gap: 4, pt: 7, pb: 7, ps: 7, pe: 7, r: "xl", bw: 1, bc: "line" })),
      ], d({ gap: 6 })),
    ])],
  // ------------------------------------------------------------------ CTA bands
  ["cta_centered", T("دعوة للحجز في المنتصف", "Centred call to action"), "cta", null, ["حجز", "cta", "زرار"],
    sec({ tone: "dark" }, d({ pt: 10, pb: 10, bg: GRAD("primary", "text", 200), align: "center" }), [
      row("1", [col([h("h2", "صحتك تستاهل ميعاد النهارده", "Your health deserves a visit today", d({ color: "white" })),
        p("احجز أونلاين في دقيقة، أو كلمنا على واتساب.", "Book online in a minute, or write to us on WhatsApp.", d({ color: "white", fs: "lg" })),
        el("buttons", { items: [btn("احجز الآن", "Book now", "@book", "white"), { link: "@whatsapp", variant: "whatsapp", size: "lg" }], fallback: true })], d({ gap: 5, maxw: 720 }))]),
    ])],
  ["cta_split_card", T("كارت دعوة بعمودين", "Split call-to-action card"), "cta", null, ["حجز", "cta", "كارت"],
    sec({}, d({ pt: 9, pb: 9 }), [
      row("1-1", [
        col([h("h2", "مش متأكد تحجز عند مين؟", "Not sure whom to book?"), p("كلمنا وهنوجهك للدكتور المناسب لحالتك.", "Call us and we point you to the right doctor.", d({ color: "muted" }))], d({ gap: 4, valign: "center" })),
        col([el("buttons", { items: [btn("كلمنا", "Call us", "@call"), { link: "@whatsapp", variant: "outline", size: "lg" }], fallback: true })], d({ valign: "center", align: "end" }, undefined, { align: "start" })),
      ], d({ pt: 8, pb: 8, ps: 9, pe: 9, r: "xl", bg: { color: "soft" }, bw: 1, bc: "line" }, undefined, { ps: 6, pe: 6 })),
    ])],
  // ------------------------------------------------------------------ vertical sets
  ["pediatrics_welcome", T("ترحيب عيادة أطفال", "Pediatric welcome"), "hero", "pediatrics", ["أطفال", "pediatrics", "kids"],
    sec({ anchor: "top" }, d({ pt: 10, pb: 10, bg: GRAD("soft", "accent", 160) }), [
      row("1-1", [
        col([el("icon", { name: "baby", size: 56, shape: "circle" }), h("h1", "رعاية لطيفة لأطفالك", "Gentle care for your children"),
          lead("عيادة مريحة للأطفال وأهاليهم: تطعيمات، متابعة نمو، وكشف بهدوء.", "A calm clinic for children and parents: vaccines, growth checks and gentle visits."),
          bookBtns("احجز لطفلك", "Book for your child")], d({ gap: 5, valign: "center" })),
        col([card("calendar", ["جدول التطعيمات", "Vaccine schedule"], ["بنفكرك بميعاد كل تطعيم.", "We remind you of every vaccine."]),
          card("smile", ["متابعة النمو", "Growth checks"], ["وزن وطول ونمو في كل زيارة.", "Weight, height and development at every visit."])], d({ gap: 5 })),
      ], d({ gap: 9, valign: "center" })),
    ])],
  ["derma_treatments", T("علاجات الجلدية والتجميل", "Dermatology and cosmetic treatments"), "services", "derma", ["جلدية", "تجميل", "derma", "ليزر"],
    sec({ anchor: "treatments", menu: T("العلاجات", "Treatments") }, d({ pt: 10, pb: 10 }), [
      row("1", [head(["العلاجات", "Treatments"], ["بشرة صحية بخطة مناسبة ليك", "Healthy skin with a plan for you"])]),
      row("1-1-1", [
        col([card("sparkle", ["تنظيف البشرة", "Skin cleansing"], ["جلسة عميقة مناسبة لنوع بشرتك.", "A deep session suited to your skin type."])], { cls: ["lift"] }),
        col([card("bolt", ["ليزر", "Laser"], ["بعد كشف وتقييم لنوع البشرة.", "After a skin assessment."])], { cls: ["lift"] }),
        col([card("leaf", ["علاج حب الشباب", "Acne care"], ["خطة علاج ومتابعة منتظمة.", "A plan with regular follow-up."])], { cls: ["lift"] }),
      ], d({ gap: 5 })),
    ])],
  ["dental_smile", T("تجميل الأسنان", "Smile makeover"), "services", "dental", ["أسنان", "dental", "تبييض", "تقويم"],
    sec({ anchor: "smile" }, d({ pt: 10, pb: 10, bg: { color: "soft" } }), [
      row("1-1", [
        col([eyebrow("تجميل الأسنان", "Cosmetic dentistry"), h("h2", "ابتسامة طبيعية ومريحة", "A natural, comfortable smile"),
          el("tabs", { items: [
            { label: T("تبييض", "Whitening"), body: T("جلسة في العيادة بعد فحص الأسنان واللثة.", "An in-clinic session after a check of teeth and gums.") },
            { label: T("فينير", "Veneers"), body: T("تصميم الابتسامة قبل التنفيذ وموافقتك على الشكل.", "Smile design first; you approve the look.") },
            { label: T("تقويم", "Braces"), body: T("تقويم شفاف أو معدني حسب الحالة.", "Clear or metal braces depending on the case.") },
          ] })], d({ gap: 5 })),
        col([pic("1:1")], d({ valign: "center" })),
      ], d({ gap: 9, valign: "center" })),
    ])],
  ["physio_conditions", T("حالات العلاج الطبيعي", "Physiotherapy conditions"), "services", "physio", ["علاج طبيعي", "physio", "ظهر", "رياضة"],
    sec({ anchor: "conditions" }, d({ pt: 10, pb: 10 }), [
      row("1", [head(["بنعالج إيه", "What we treat"], ["ارجع لحركتك الطبيعية", "Get back to moving well"])]),
      row("1-1-1-1", [
        col([card("bone", ["آلام الظهر والرقبة", "Back and neck pain"], ["تقييم وتمارين وعلاج يدوي.", "Assessment, exercise and manual therapy."])]),
        col([card("bolt", ["إصابات الملاعب", "Sports injuries"], ["تأهيل للرجوع للتمرين بأمان.", "Rehab to return to sport safely."])]),
        col([card("users", ["بعد العمليات", "After surgery"], ["برنامج تأهيل بالتنسيق مع الجراح.", "A rehab plan with your surgeon."])]),
        col([card("heart", ["كبار السن", "Older adults"], ["توازن وقوة ومنع السقوط.", "Balance, strength and fall prevention."])]),
      ], d({ gap: 5 })),
    ])],
  // ------------------------------------------------------------------ headers and footers (replace the site's own)
  ["header_cta", T("هيدر بزرار حجز", "Header with a booking button"), "header", null, ["هيدر", "header", "قائمة"],
    sec({}, { sticky: true, desktop: { pt: 3, pb: 3, bg: { color: "surface" }, sh: "sm" } }, [row("1", [col([el("header", { logo: true, menu: "auto", call: false, langs: true, cta: T("احجز", "Book"), cta_link: "@book" })])])])],
  ["header_dark", T("هيدر غامق بالتليفون", "Dark header with phone"), "header", null, ["هيدر", "header", "غامق"],
    sec({ tone: "dark" }, { sticky: true, desktop: { pt: 3, pb: 3, bg: { color: "text" } } }, [row("1", [col([el("header", { logo: true, menu: "auto", call: true, langs: true })])])])],
  ["footer_columns", T("فوتر بأعمدة وروابط", "Footer with columns"), "footer", null, ["فوتر", "footer", "روابط"],
    sec({ tone: "dark" }, d({ pt: 9, pb: 7, bg: { color: "text" } }), [
      row("1", [col([el("footer", { text: T("نستقبلكم بمواعيد مسبقة، ونرد على الطلبات في أوقات العمل.", "Visits by appointment; we answer during opening hours."),
        links: [{ label: T("الخصوصية", "Privacy"), link: "/privacy" }, { label: T("احجز", "Book"), link: "@book" }], hours: true })])]),
    ])],
  ["footer_minimal", T("فوتر بسيط", "Minimal footer"), "footer", null, ["فوتر", "footer", "بسيط"],
    sec({}, d({ pt: 7, pb: 7, bg: { color: "soft" }, align: "center" }), [
      row("1", [col([el("footer", { text: T("{clinic} · رعاية تثق فيها", "{clinic} · care you can trust"), hours: false })])]),
    ])],
];
