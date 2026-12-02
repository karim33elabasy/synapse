// More ready sections (spec 025 Phase C, T203): 30 designs grouped by purpose (`category`) and vertical, with search
// words (`tags`). Same rules as the first sixteen (index.ts): every entry passes validateSite, texts are ar + en, no
// pictures are needed (an empty picture slot shows "drop a picture here" in the editor and nothing on the site), clinic
// data comes from widgets, testimonials / before-after stay hidden until the owner records consent, prices in cards are
// examples the owner replaces. Header / footer designs replace the site's global header / footer.

import type { I18n } from "../types.ts";
import { bgPic, bookBtns, btn, card, check, col, d, el, eyebrow, GRAD, h, head, lead, p, pic, row, sec, T } from "./dsl.ts";
import { SAMPLES, samplePath } from "../samples.ts";
import type { Item } from "./dsl.ts";

const cardCol = (c: Item, style?: Parameters<typeof col>[1]) => col([c], style);

/** [key, name, category, vertical, tags, item] */
export const MORE: [string, I18n, string, string | null, string[], Item][] = [
  // ------------------------------------------------------------------ heroes
  // clean: text at the start, a tall picture at the end, nothing else.
  ["hero_image_end", T("هيرو بصورة على الجنب", "Hero with a picture beside"), "hero", null, ["صورة", "image", "split", "عمودين"],
    sec({ anchor: "top" }, d({ pt: 10, pb: 10 }, undefined, { pt: 8, pb: 8 }), [
      row("1-1", [
        col([eyebrow("{clinic}", "{clinic}"),
          h("h1", "رعاية متخصصة قريبة منك", "Specialist care close to you", d({ fs: "5xl" }, undefined, { fs: "3xl" })),
          lead("كشف دقيق، خطة علاج واضحة، ومتابعة بعد الزيارة. احجز أونلاين واحنا نأكد معاك.", "A careful check-up, a clear plan and follow-up after your visit. Book online and we confirm."),
          bookBtns(), check(["مواعيد مسبقة من غير انتظار", "Appointments, no waiting"], ["أسعار واضحة قبل أي خطوة", "Clear prices before any step"])], d({ gap: 5, valign: "center" })),
        col([pic("clinic_room", "4:5", d({ r: "lg" }))], d({ valign: "center" })),
      ], d({ gap: 10, valign: "center" }, undefined, { reverse: true })),
    ])],
  // soft: a round picture on a dotted tint, numbers below the text.
  ["hero_image_start", T("هيرو بصورة في البداية وشريط ثقة", "Picture-first hero with trust strip"), "hero", null, ["صورة", "image", "ثقة"],
    sec({ anchor: "top" }, { cls: ["dots"], ...d({ pt: 10, pb: 9, bg: { color: "soft" } }) }, [
      row("1-1", [
        col([pic("smile", "1:1", { cls: ["raised"], ...d({ r: "full", maxw: 460 }) })], d({ valign: "center", align: "center" })),
        col([h("h1", "ابتسامتك… مسؤوليتنا", "Your smile is our job", d({ fs: "5xl" }, undefined, { fs: "3xl" })),
          p("فريق {clinic} بيستقبلك بخطة مكتوبة وتكلفة معروفة، وبيتابع معاك لحد ما تخلص.", "The {clinic} team gives you a written plan and a known cost, and follows up until you are done.", d({ fs: "lg", color: "muted" })),
          el("buttons", { items: [btn("احجز كشف", "Book a check-up", "@book"), { link: "@call", variant: "outline", size: "lg" }], fallback: true }, { cls: ["pill"] }),
          el("stats", { items: [{ kind: "doctors" }, { kind: "services" }], animate: true })], d({ gap: 5, valign: "center" })),
      ], d({ gap: 9, valign: "center" })),
    ])],
  // bold: a dark band with the intro video (sample cover until the owner adds a video).
  ["hero_video", T("هيرو بفيديو تعريفي", "Hero with an intro video"), "hero", null, ["فيديو", "video", "يوتيوب"],
    sec({ anchor: "top", tone: "dark" }, { cls: ["glow"], ...d({ pt: 10, pb: 10, bg: { color: "text" } }) }, [
      row("1", [col([eyebrow("جولة في العيادة", "A tour of the clinic", "light"), h("h1", "شوف العيادة قبل ما تيجي", "See the clinic before you come", d({ color: "white", fs: "5xl" }, undefined, { fs: "3xl" })),
        p("دقيقة واحدة تعرّفك على الفريق والأجهزة وطريقة الحجز.", "One minute to meet the team, the equipment and how booking works.", d({ fs: "lg", color: "white" })),
      ], d({ gap: 4, align: "center", maxw: 760 }))]),
      row("1", [col([el("video", { provider: "youtube", ratio: "16:9", title: T("فيديو تعريفي بالعيادة", "Clinic intro video"), poster: samplePath("video_poster") }, d({ r: "xl", sh: "xl" })),
        el("buttons", { items: [btn("احجز موعدك", "Book a visit", "@book", "white"), { link: "@whatsapp", variant: "outline", size: "lg" }], fallback: true }, d({ align: "center" }))], d({ gap: 6, maxw: 980 }))], d({ mt: 7 })),
    ])],
  // soft: a soft glow, the form in a raised card in the middle.
  ["hero_center_form", T("هيرو في المنتصف مع فورم الحجز", "Centred hero with booking form"), "hero", null, ["فورم", "form", "حجز", "landing"],
    sec({ anchor: "top" }, { cls: ["glow"], ...d({ pt: 10, pb: 10, bg: { color: "soft" } }, undefined, { pt: 8, pb: 8 }) }, [
      row("1", [col([el("badge", { text: T("حجز سريع", "Quick booking"), tone: "primary", icon: "calendar" }), h("h1", "احجز كشفك في أقل من دقيقة", "Book your visit in under a minute", d({ align: "center", fs: "4xl" })),
        p("سيب اسمك ورقمك واحنا نكلمك نأكد الميعاد.", "Leave your name and number and we call to confirm.", d({ color: "muted", fs: "lg", align: "center" }))], d({ maxw: 760, align: "center", gap: 4 }))]),
      row("1", [col([el("form", { title: T("طلب حجز", "Booking request"), ask_doctor: true, ask_day: true, consent: "consent.v1" })],
        { cls: ["raised"], ...d({ maxw: 620, pt: 7, pb: 7, ps: 7, pe: 7, r: "xl", bg: { color: "surface" } }, undefined, { ps: 5, pe: 5 }) })], d({ mt: 7 })),
    ])],
  // bold: the portrait over a colour band at the end.
  ["hero_doctor", T("هيرو مع صورة الدكتور", "Hero with the doctor's portrait"), "hero", null, ["دكتور", "doctor", "portrait", "بورتريه"],
    sec({ anchor: "top" }, { cls: ["split"], ...d({ pt: 10, pb: 10 }) }, [
      row("1-1", [
        col([eyebrow("استشاري", "Consultant"), h("h1", "خبرة تطمّنك، ومعاملة تحترمك", "Experience you trust, care that respects you", d({ fs: "5xl" }, undefined, { fs: "3xl" })),
          lead("هتقابل الدكتور بنفسه، يسمعك ويشرحلك كل الخيارات بهدوء قبل أي قرار.", "You see the doctor in person, who listens and explains every option calmly before any decision."),
          bookBtns("احجز مع الدكتور", "Book with the doctor"),
          el("doctor", { button: false }, d({ mt: 3 }))], d({ gap: 5, valign: "center" })),
        col([pic("doctor", "4:5", { cls: ["raised"], ...d({ r: "xl" }) })], d({ valign: "center" })),
      ], d({ gap: 10, valign: "center" })),
    ])],
  // ------------------------------------------------------------------ services
  // clean: a faint grid, a narrow price list.
  ["services_prices", T("قائمة خدمات بالأسعار", "Services list with prices"), "services", null, ["أسعار", "prices", "قائمة"],
    sec({ anchor: "prices", menu: T("الأسعار", "Prices") }, { cls: ["grid"], ...d({ pt: 10, pb: 10 }) }, [
      row("1", [head(["الأسعار", "Prices"], ["أسعار واضحة من الأول", "Clear prices from the start"], ["الأسعار من بيانات العيادة وبتتأكد بعد الكشف.", "Prices come from the clinic's data and are confirmed after the check-up."])]),
      row("1", [col([el("services", { items: "all", group_by_specialty: false })], d({ maxw: 860 }))]),
    ])],
  // soft: tabs inside a rounded card on a tint.
  ["services_tabs", T("خدمات في تابات حسب التخصص", "Services in tabs by specialty"), "services", null, ["تابات", "tabs", "تخصص"],
    sec({ anchor: "services", menu: T("الخدمات", "Services") }, d({ pt: 10, pb: 10, bg: { color: "soft" } }), [
      row("1-2", [
        col([eyebrow("خدماتنا", "Our services"), h("h2", "اختار التخصص", "Pick a specialty", d({ fs: "4xl" })), pic("clinic_room", "4:3", d({ r: "xl", mt: 4 }))], d({ gap: 4 })),
        col([el("tabs", { items: [
          { label: T("كشف واستشارة", "Check-up"), body: T("كشف شامل وشرح للحالة وخطة مكتوبة.\n- قياس العلامات الحيوية\n- مراجعة التحاليل السابقة\n- خطة علاج واضحة", "A full check-up, an explanation and a written plan.\n- Vital signs\n- Review of previous tests\n- A clear plan") },
          { label: T("متابعة", "Follow-up"), body: T("زيارات متابعة بمواعيد مسبقة، ورسالة تذكير قبلها بيوم.", "Follow-up visits by appointment, with a reminder the day before.") },
          { label: T("إجراءات", "Procedures"), body: T("إجراءات بسيطة في العيادة بعد شرح كامل وموافقتك.", "Simple in-clinic procedures after a full explanation and your consent.") },
        ] })], { cls: ["raised"], ...d({ pt: 7, pb: 7, ps: 7, pe: 7, r: "xl", bg: { color: "surface" } }, undefined, { ps: 5, pe: 5 }) }),
      ], d({ gap: 8, valign: "center" })),
    ])],
  // bold: a dark band, the picture at the start, white text.
  ["services_featured", T("خدمة مميزة بالتفصيل", "Featured service"), "services", null, ["مميزة", "featured", "خدمة"],
    sec({ anchor: "featured", tone: "dark" }, d({ pt: 10, pb: 10, bg: GRAD("text", "primary", 150) }), [
      row("1-1", [
        col([pic("smile", "4:3", d({ r: "xl", sh: "xl" }))], d({ valign: "center" })),
        col([eyebrow("الأكثر طلبًا", "Most requested", "light"), h("h2", "جلسة واحدة… فرق واضح", "One session, a clear difference", d({ fs: "4xl", color: "white" })),
          p("اشرح هنا الخدمة اللي بتميز عيادتك: بتتعمل إزاي، بتاخد قد إيه، ومين يناسبه.", "Describe the service your clinic is known for: how it is done, how long it takes and who it suits.", d({ color: "white" })),
          check(["بإشراف استشاري", "Under a consultant"], ["مواد معتمدة", "Approved materials"], ["متابعة بعد الجلسة", "Follow-up after the session"]),
          el("buttons", { items: [btn("احجز الخدمة", "Book this service", "@book", "white")], fallback: true })], d({ gap: 5, valign: "center" })),
      ], d({ gap: 9, valign: "center" })),
    ])],
  // ------------------------------------------------------------------ doctors
  // bold: a dark band, the team as a swipeable strip.
  ["doctors_carousel", T("الأطباء في شريط يتحرك", "Doctors carousel"), "doctors", null, ["كاروسيل", "carousel", "فريق"],
    sec({ anchor: "doctors", menu: T("الأطباء", "Doctors"), tone: "dark" }, d({ pt: 10, pb: 10, bg: { color: "primary" } }), [
      row("2-1", [
        col([eyebrow("فريقنا", "Our team", "light"), h("h2", "تعرّف على أطبائنا", "Meet our doctors", d({ fs: "4xl", color: "white" }))], d({ gap: 4 })),
        col([p("اسحب لتشوف باقي الفريق.", "Swipe to see the whole team.", d({ color: "white" }))], d({ valign: "end", align: "end" }, undefined, { align: "start" })),
      ], d({ valign: "end" })),
      row("1", [col([el("doctors", { items: "all" }, { cls: ["carousel"] })])]),
    ])],
  // soft: a round portrait, the doctor's words, a soft glow.
  ["doctor_spotlight", T("دكتور في الواجهة", "Doctor spotlight"), "doctors", null, ["دكتور", "spotlight", "بروفايل"],
    sec({ anchor: "doctor" }, { cls: ["glow"], ...d({ pt: 10, pb: 10 }) }, [
      row("1-2", [
        col([pic("doctor", "1:1", { cls: ["raised"], ...d({ r: "full" }) })], d({ valign: "center" })),
        col([eyebrow("تعرّف على الدكتور", "Meet the doctor"), el("doctor", {}),
          el("quote", { text: T("هدفي إن كل مريض يخرج فاهم حالته ومطمّن على خطته.", "My aim is that every patient leaves understanding their condition and at ease with the plan.") }),
          check(["خبرة في الحالات الدقيقة", "Experience with complex cases"], ["عضو في جمعيات طبية", "Member of medical societies"])], d({ gap: 5, valign: "center" })),
      ], d({ gap: 10, valign: "center" })),
    ])],
  // ------------------------------------------------------------------ trust
  // soft: four raised number cards on white.
  ["stats_cards", T("أرقام في كروت", "Numbers in cards"), "trust", null, ["أرقام", "stats", "counter"],
    sec({}, d({ pt: 9, pb: 9 }), [
      row("1-1-1-1", [
        col([el("icon", { name: "award", size: 26, shape: "circle" }, d({ align: "center" })), el("counter", { value: 10, suffix: T("+", "+"), label: T("سنين خبرة", "years of experience"), animate: true })], { cls: ["raised"], ...d({ align: "center", gap: 3, pt: 7, pb: 7, r: "xl", bg: { color: "surface" } }) }),
        col([el("icon", { name: "users", size: 26, shape: "circle" }, d({ align: "center" })), el("counter", { value: 5000, suffix: T("+", "+"), label: T("مريض اتعالج", "patients treated"), animate: true })], { cls: ["raised"], ...d({ align: "center", gap: 3, pt: 7, pb: 7, r: "xl", bg: { color: "surface" } }) }),
        col([el("icon", { name: "stethoscope", size: 26, shape: "circle" }, d({ align: "center" })), el("stats", { items: [{ kind: "doctors" }], animate: true })], { cls: ["raised"], ...d({ align: "center", gap: 3, pt: 7, pb: 7, r: "xl", bg: { color: "surface" } }) }),
        col([el("icon", { name: "heart", size: 26, shape: "circle" }, d({ align: "center" })), el("stats", { items: [{ kind: "services" }], animate: true })], { cls: ["raised"], ...d({ align: "center", gap: 3, pt: 7, pb: 7, r: "xl", bg: { color: "surface" } }) }),
      ], d({ gap: 5 })),
    ])],
  // clean: a compact strip of insurers (sample marks until the owner adds theirs), lines above and below.
  ["insurance_logos", T("شركات التأمين", "Insurance companies"), "trust", null, ["تأمين", "insurance", "شعارات", "logos"],
    sec({ anchor: "insurance" }, d({ pt: 8, pb: 8 }), [
      row("1", [col([h("h3", "بنتعامل مع شركات التأمين دي", "We work with these insurers"), p("اسألنا عن تغطية شركتك قبل الزيارة.", "Ask us about your cover before your visit.", d({ color: "muted" }))], d({ gap: 2, align: "center" }))]),
      row("1", [col([el("logos", { gray: true, items: [1, 2, 3, 4, 5, 6].map((i) => ({ src: samplePath(`insurer_${i}`), alt: SAMPLES[`insurer_${i}`].alt })) })])],
        d({ pt: 6, pb: 6, ps: 6, pe: 6, bw: 1, bc: "line", r: "xl" }, undefined, { ps: 4, pe: 4 })),
    ])],
  // soft: a picture of a certificate and three raised cards on a dotted tint.
  ["certificates", T("شهادات واعتمادات", "Certificates and accreditations"), "trust", null, ["شهادات", "certificates", "اعتماد"],
    sec({ anchor: "certificates" }, { cls: ["dots"], ...d({ pt: 10, pb: 10, bg: { color: "soft" } }) }, [
      row("1-2", [
        col([eyebrow("اعتماداتنا", "Accreditations"), h("h2", "معايير بتطمّنك", "Standards you can rely on", d({ fs: "4xl" })), pic("certificate", "4:3", { cls: ["raised"], ...d({ r: "xl" }) })], d({ gap: 4 })),
        col([
          card("award", ["ترخيص وزارة الصحة", "Ministry of Health licence"], ["العيادة مرخصة وبتلتزم بكل اشتراطات التعقيم.", "Licensed, following every sterilisation rule."], { cls: ["raised"] }),
          card("shield", ["مكافحة العدوى", "Infection control"], ["بروتوكول تعقيم معتمد ومراجعة دورية.", "An approved protocol, reviewed regularly."], { cls: ["raised"] }),
          card("stethoscope", ["زمالات وشهادات", "Fellowships"], ["أطباء حاصلين على شهادات وزمالات معترف بيها.", "Doctors with recognised degrees and fellowships."], { cls: ["raised"] }),
        ], d({ gap: 4, valign: "center" })),
      ], d({ gap: 9 })),
    ])],
  // ------------------------------------------------------------------ offers
  // bold: a picture under the brand colour, the countdown at the end.
  ["offer_band_countdown", T("شريط عرض بعدّاد", "Offer band with countdown"), "offer", null, ["عرض", "offer", "عداد", "countdown"],
    sec({ anchor: "offer", tone: "dark" }, d({ pt: 9, pb: 9, bg: bgPic("clinic_room", "primary", 85) }), [
      row("2-1", [
        col([eyebrow("لفترة محدودة", "Limited time", "light"), h("h2", "خصم على الكشف الأول للمرضى الجدد", "A discount on your first visit", d({ color: "white", fs: "4xl" })),
          p("احجز قبل انتهاء العرض وهنأكدلك الميعاد على واتساب.", "Book before the offer ends and we confirm on WhatsApp.", d({ color: "white", fs: "lg" }))], d({ gap: 4, valign: "center" })),
        col([el("countdown", { until: "2027-12-31T23:59", label: T("العرض بيخلص بعد", "Offer ends in"), ended: T("العرض انتهى", "The offer has ended") }),
          el("buttons", { items: [btn("احجز بالعرض", "Book with the offer", "@book", "white")], fallback: true })], { cls: ["glass"], ...d({ gap: 4, valign: "center", align: "center", pt: 6, pb: 6, ps: 5, pe: 5, r: "xl" }) }),
      ], d({ gap: 9, valign: "center" })),
    ])],
  // clean: three framed columns, the middle one stands out.
  ["price_table", T("جدول أسعار باقات", "Price table"), "offer", null, ["أسعار", "باقات", "pricing", "table"],
    sec({ anchor: "packages", menu: T("الباقات", "Packages") }, d({ pt: 10, pb: 10 }), [
      row("1", [head(["الباقات", "Packages"], ["اختار اللي يناسبك", "Pick what suits you"], ["الأسعار أمثلة: عدّلها بأسعار عيادتك.", "Example prices: replace them with your clinic's."])]),
      row("1-1-1", [
        col([h("h3", "أساسي", "Basic"), h("h2", "٥٠٠ ج.م", "EGP 500"), check(["كشف", "Check-up"], ["خطة علاج", "Treatment plan"]),
          el("button", { label: T("احجز", "Book"), link: "@book", variant: "outline", full: true, fallback: true })], d({ gap: 4, pt: 7, pb: 7, ps: 6, pe: 6, r: "lg", bw: 1, bc: "line" })),
        col([el("badge", { text: T("الأكثر طلبًا", "Most popular"), tone: "light" }), h("h3", "متكامل", "Complete", d({ color: "white" })), h("h2", "١٢٠٠ ج.م", "EGP 1,200", d({ color: "white" })),
          check(["كشف", "Check-up"], ["أشعة", "X-ray"], ["جلسة", "One session"]), el("button", { label: T("احجز", "Book"), link: "@book", variant: "white", full: true, fallback: true })],
          d({ gap: 4, pt: 7, pb: 7, ps: 6, pe: 6, r: "lg", sh: "xl", bg: { color: "primary" } })),
        col([h("h3", "متابعة", "Follow-up"), h("h2", "٨٠٠ ج.م", "EGP 800"), check(["٣ زيارات", "3 visits"], ["رسائل تذكير", "Reminders"]),
          el("button", { label: T("احجز", "Book"), link: "@book", variant: "outline", full: true, fallback: true })], d({ gap: 4, pt: 7, pb: 7, ps: 6, pe: 6, r: "lg", bw: 1, bc: "line" })),
      ], d({ gap: 6, valign: "stretch" })),
    ])],
  // bold: a dark band with two glass panels.
  ["package_compare", T("مقارنة باقتين", "Two-package comparison"), "offer", null, ["مقارنة", "compare", "باقات"],
    sec({ anchor: "compare", tone: "dark" }, { cls: ["glow"], ...d({ pt: 10, pb: 10, bg: { color: "text" } }) }, [
      row("1", [head(null, ["قارن واختار", "Compare and choose"])]),
      row("1-1", [
        col([h("h3", "الباقة العادية", "Standard"), el("list", { icon: "check", items: [{ text: T("كشف ومتابعة واحدة", "One check-up and one follow-up") }, { text: T("مواعيد الأيام العادية", "Weekday appointments") }] }),
          el("button", { label: T("اختار العادية", "Choose standard"), link: "@book", variant: "outline", fallback: true })], { cls: ["glass"], ...d({ gap: 4, pt: 7, pb: 7, ps: 7, pe: 7, r: "xl" }) }),
        col([el("badge", { text: T("الأوفر", "Best value"), tone: "accent" }), h("h3", "الباقة المميزة", "Premium"), el("list", { icon: "star", items: [{ text: T("كشف ومتابعتين", "Check-up and two follow-ups") }, { text: T("أولوية في المواعيد", "Priority appointments") }, { text: T("متابعة على واتساب", "WhatsApp follow-up") }] }),
          el("button", { label: T("اختار المميزة", "Choose premium"), link: "@book", variant: "white", fallback: true })], d({ gap: 4, pt: 7, pb: 7, ps: 7, pe: 7, r: "xl", sh: "xl", bg: { color: "primary" } })),
      ], d({ gap: 6, maxw: 980 })),
    ])],
  // ------------------------------------------------------------------ social proof
  // soft: a dotted tint, three columns of reviews.
  ["testimonials_wall", T("حائط آراء المرضى", "Testimonials wall"), "social", null, ["آراء", "reviews", "testimonials"],
    sec({ anchor: "reviews", menu: T("الآراء", "Reviews") }, { cls: ["dots"], ...d({ pt: 10, pb: 10, bg: { color: "soft" } }) }, [
      row("1", [col([el("testimonials", { title: T("المرضى بيقولوا إيه", "What patients say"), intro: T("كل رأي منشور بموافقة صاحبه.", "Every review is published with consent."), items: [] }, d({ cols: 3 }))])]),
    ])],
  // bold: a dark band with a sample comparison picture and the pairs below (each pair needs a recorded consent).
  ["before_after_slider", T("قبل وبعد بشكل مميز", "Before / after showcase"), "social", "derma", ["قبل وبعد", "before after", "نتائج", "تجميل"],
    sec({ anchor: "results", tone: "dark" }, { cls: ["glow"], ...d({ pt: 10, pb: 10, bg: { color: "text" } }) }, [
      row("1-1", [
        col([eyebrow("النتايج", "Results", "light"), h("h2", "نتائج حقيقية بموافقة أصحابها", "Real results, shared with consent", d({ fs: "4xl", color: "white" })),
          p("كل صورة منشورة بموافقة مسجّلة من المريض. النتايج بتختلف من شخص للتاني.", "Every picture is published with the patient's recorded consent. Results vary from person to person.", d({ color: "white" }))], d({ gap: 4, valign: "center" })),
        col([pic("before_after", "16:9", d({ r: "xl", sh: "xl" }))], d({ valign: "center" })),
      ], d({ gap: 9, valign: "center" })),
      row("1", [col([el("before_after", { title: T("قبل وبعد", "Before and after"), pairs: [] })])]),
    ])],
  // clean: one framed card in the middle, stars on top.
  ["review_stars", T("تقييم بالنجوم", "Review stars"), "social", null, ["نجوم", "stars", "تقييم", "rating"],
    sec({}, d({ pt: 9, pb: 9 }), [
      row("1", [col([
        h("h3", "★★★★★", "★★★★★", d({ color: "accent", align: "center", fs: "3xl" })),
        h("h2", "تقييم المرضى على جوجل", "Patients rate us on Google", d({ align: "center" })),
        p("اكتب هنا متوسط تقييمك وعدد التقييمات كما يظهر في صفحة العيادة على جوجل.", "Write your average rating and the number of reviews as shown on your Google page.", d({ color: "muted", align: "center" })),
        el("buttons", { items: [btn("شوف التقييمات", "See the reviews", "@map", "outline", "md")], fallback: true }, d({ align: "center" }))], d({ gap: 4, maxw: 720, align: "center", pt: 8, pb: 8, ps: 8, pe: 8, r: "lg", bw: 1, bc: "line" }, undefined, { ps: 5, pe: 5 }))]),
    ])],
  // ------------------------------------------------------------------ FAQ, steps
  // soft: the questions in a raised card on a tint.
  ["faq_centered", T("أسئلة شائعة في المنتصف", "Centred FAQ"), "faq", null, ["أسئلة", "faq", "accordion"],
    sec({ anchor: "faq", menu: T("أسئلة", "FAQ") }, { cls: ["glow"], ...d({ pt: 10, pb: 10, bg: { color: "soft" } }) }, [
      row("1", [head(["أسئلة شائعة", "FAQ"], ["كل اللي محتاج تعرفه", "Everything you need to know"])]),
      row("1", [col([el("accordion", { first_open: true, items: [
        { title: T("بتاخدوا كشف من غير ميعاد؟", "Do you see patients without an appointment?"), body: T("بنفضّل الحجز المسبق علشان متستناش، ولو فيه مكان بنستقبلك.", "We prefer appointments so you do not wait; walk-ins are seen when there is room.") },
        { title: T("الدفع بيكون إزاي؟", "How do I pay?"), body: T("كاش أو كارت في العيادة. اسألنا عن التأمين.", "Cash or card at the clinic. Ask us about insurance.") },
        { title: T("فيه متابعة بعد الزيارة؟", "Is there follow-up?"), body: T("أيوه، بنكلمك أو نبعتلك واتساب نطمن عليك.", "Yes, we call or message you on WhatsApp.") },
        { title: T("أقدر ألغي الميعاد؟", "Can I cancel?"), body: T("أكيد، بلغنا قبلها بيوم لو تقدر.", "Of course; please tell us a day before if you can.") },
      ] })], { cls: ["raised"], ...d({ maxw: 820, pt: 6, pb: 6, ps: 6, pe: 6, r: "xl", bg: { color: "surface" } }, undefined, { ps: 4, pe: 4 }) })]),
    ])],
  // bold: the brand colour with three big numbered steps.
  ["steps_process", T("خطوات زيارتك", "How your visit works"), "steps", null, ["خطوات", "steps", "process", "طريقة"],
    sec({ anchor: "steps", tone: "dark" }, d({ pt: 10, pb: 10, bg: GRAD("primary", "accent", 120) }), [
      row("1", [head(["إزاي بنشتغل", "How it works"], ["٣ خطوات بس", "Just three steps"])]),
      row("1-1-1", [
        col([h("h2", "٠١", "01", d({ fs: "5xl", color: "white" })), h("h3", "احجز أونلاين", "Book online", d({ color: "white" })), p("اختار الدكتور واليوم في دقيقة.", "Pick a doctor and a day in a minute.", d({ color: "white" }))], { cls: ["glass"], ...d({ gap: 3, pt: 7, pb: 7, ps: 6, pe: 6, r: "xl" }) }),
        col([h("h2", "٠٢", "02", d({ fs: "5xl", color: "white" })), h("h3", "نأكد معاك", "We confirm", d({ color: "white" })), p("بنكلمك أو نبعت واتساب بالميعاد.", "We call or message you with the time.", d({ color: "white" }))], { cls: ["glass"], ...d({ gap: 3, pt: 7, pb: 7, ps: 6, pe: 6, r: "xl" }) }),
        col([h("h2", "٠٣", "03", d({ fs: "5xl", color: "white" })), h("h3", "زيارتك", "Your visit", d({ color: "white" })), p("كشف وشرح وخطة مكتوبة ومتابعة.", "Check-up, explanation, written plan and follow-up.", d({ color: "white" }))], { cls: ["glass"], ...d({ gap: 3, pt: 7, pb: 7, ps: 6, pe: 6, r: "xl" }) }),
      ], d({ gap: 6 })),
    ])],
  // soft: a picture and the plan as a numbered list in a card.
  ["steps_timeline", T("خطة العلاج خطوة بخطوة", "Treatment plan, step by step"), "steps", "physio", ["خطة", "timeline", "علاج طبيعي", "جلسات"],
    sec({ anchor: "plan" }, d({ pt: 10, pb: 10, bg: { color: "soft" } }), [
      row("1-1", [
        col([eyebrow("خطة العلاج", "Treatment plan"), h("h2", "من أول تقييم لحد ما ترجع لحركتك", "From the first assessment back to moving freely", d({ fs: "4xl" })),
          p("الجلسات بتتحدد بعد التقييم، وبنراجع التقدم كل أسبوع.", "Sessions are set after the assessment; progress is reviewed weekly.", d({ color: "muted" })),
          pic("physio", "16:9", d({ r: "xl" }))], d({ gap: 4 })),
        col([el("list", { ordered: true, items: [
          { text: T("تقييم شامل للحركة والألم", "A full assessment of movement and pain") },
          { text: T("خطة جلسات مكتوبة بعددها وأهدافها", "A written plan with the number of sessions and goals") },
          { text: T("تمارين في البيت بفيديوهات بسيطة", "Home exercises with short videos") },
          { text: T("مراجعة أسبوعية وتعديل الخطة", "A weekly review and plan changes") },
        ] }, d({ fs: "lg" }))], { cls: ["raised"], ...d({ pt: 8, pb: 8, ps: 7, pe: 7, r: "xl", bg: { color: "surface" }, valign: "center" }) }),
      ], d({ gap: 9, valign: "center" })),
    ])],
  // ------------------------------------------------------------------ contact
  // clean: a faint grid, hours and contact beside the map.
  ["contact_map_hours", T("خريطة ومواعيد وفروع", "Map, hours and branches"), "contact", null, ["خريطة", "map", "مواعيد", "hours", "فروع"],
    sec({ anchor: "contact", menu: T("تواصل", "Contact") }, { cls: ["grid"], ...d({ pt: 10, pb: 10 }) }, [
      row("1", [head(["زورنا", "Visit us"], ["قريبين منك", "Close to you"])]),
      row("1-1", [
        col([el("hours", { title: T("مواعيد العمل", "Opening hours"), show_map_link: true }), el("contact", { call: true, directions: true })], d({ gap: 5, pt: 6, pb: 6, ps: 6, pe: 6, r: "lg", bw: 1, bc: "line", bg: { color: "surface" } })),
        col([el("map", { height: 420, zoom: 15 }, d({ r: "lg" }))]),
      ], d({ gap: 6 })),
      row("1", [col([el("branches", { map: false })])], d({ mt: 7 })),
    ])],
  // soft: two rounded tinted cards.
  ["contact_whatsapp_band", T("تواصل سريع واتساب واتصال", "Quick contact: WhatsApp and call"), "contact", null, ["واتساب", "whatsapp", "اتصال", "call"],
    sec({ anchor: "quick-contact" }, d({ pt: 9, pb: 9 }), [
      row("1-1", [
        col([el("icon", { name: "whatsapp", size: 30, shape: "circle" }), el("whatsapp", { title: T("اسألنا على واتساب", "Ask us on WhatsApp"), text: T("بنرد في مواعيد العمل.", "We answer during opening hours.") })], { cls: ["dots"], ...d({ gap: 3, pt: 7, pb: 7, ps: 7, pe: 7, r: "xl", bg: { color: "soft" } }) }),
        col([el("icon", { name: "phone", size: 30, shape: "circle" }), h("h3", "أو كلمنا", "Or call us"), el("call", { variant: "primary" }), p("بنرد في مواعيد العمل، ولو مشغولين بنرجعلك.", "We answer during opening hours and call back if busy.", d({ color: "muted" }))], { cls: ["raised"], ...d({ gap: 3, pt: 7, pb: 7, ps: 7, pe: 7, r: "xl", bg: { color: "surface" } }) }),
      ], d({ gap: 6 })),
    ])],
  // ------------------------------------------------------------------ CTA bands
  // bold: a picture under the brand colour, centred.
  ["cta_centered", T("دعوة للحجز في المنتصف", "Centred call to action"), "cta", null, ["حجز", "cta", "زرار"],
    sec({ tone: "dark" }, d({ pt: 11, pb: 11, bg: bgPic("hero_wide", "primary", 82, 70), align: "center" }), [
      row("1", [col([h("h2", "صحتك تستاهل ميعاد النهارده", "Your health deserves a visit today", d({ color: "white", fs: "5xl" }, undefined, { fs: "3xl" })),
        p("احجز أونلاين في دقيقة، أو كلمنا على واتساب.", "Book online in a minute, or write to us on WhatsApp.", d({ color: "white", fs: "lg" })),
        el("buttons", { items: [btn("احجز الآن", "Book now", "@book", "white"), { link: "@whatsapp", variant: "whatsapp", size: "lg" }], fallback: true })], d({ gap: 5, maxw: 760 }))]),
    ])],
  // clean: one framed line with the buttons at the end.
  ["cta_split_card", T("كارت دعوة بعمودين", "Split call-to-action card"), "cta", null, ["حجز", "cta", "كارت"],
    sec({}, d({ pt: 9, pb: 9 }), [
      row("1-1", [
        col([h("h2", "مش متأكد تحجز عند مين؟", "Not sure whom to book?"), p("كلمنا وهنوجهك للدكتور المناسب لحالتك.", "Call us and we point you to the right doctor.", d({ color: "muted" }))], d({ gap: 3, valign: "center" })),
        col([el("buttons", { items: [btn("كلمنا", "Call us", "@call"), { link: "@whatsapp", variant: "outline", size: "lg" }], fallback: true })], d({ valign: "center", align: "end" }, undefined, { align: "start" })),
      ], d({ pt: 7, pb: 7, ps: 8, pe: 8, r: "lg", bw: 1, bc: "line", bs: "dashed" }, undefined, { ps: 5, pe: 5 })),
    ])],
  // ------------------------------------------------------------------ vertical sets
  // soft: pastel glow, a playful picture, pill buttons.
  ["pediatrics_welcome", T("ترحيب عيادة أطفال", "Pediatric welcome"), "hero", "pediatrics", ["أطفال", "pediatrics", "kids"],
    sec({ anchor: "top" }, { cls: ["glow"], ...d({ pt: 10, pb: 10, bg: { color: "soft" } }) }, [
      row("1-1", [
        col([el("badge", { text: T("عيادة أطفال", "Children's clinic"), tone: "accent", icon: "baby" }), h("h1", "رعاية لطيفة لأطفالك", "Gentle care for your children", d({ fs: "5xl" }, undefined, { fs: "3xl" })),
          lead("عيادة مريحة للأطفال وأهاليهم: تطعيمات، متابعة نمو، وكشف بهدوء.", "A calm clinic for children and parents: vaccines, growth checks and gentle visits."),
          el("buttons", { items: [btn("احجز لطفلك", "Book for your child", "@book"), { link: "@whatsapp", variant: "outline", size: "lg" }], fallback: true }, { cls: ["pill"] })], d({ gap: 5, valign: "center" })),
        col([pic("kids", "1:1", { cls: ["raised"], ...d({ r: "full", maxw: 480 }) })], d({ valign: "center", align: "center" })),
      ], d({ gap: 9, valign: "center" })),
      row("1-1-1", [
        cardCol(card("calendar", ["جدول التطعيمات", "Vaccine schedule"], ["بنفكرك بميعاد كل تطعيم.", "We remind you of every vaccine."], { cls: ["raised"] })),
        cardCol(card("smile", ["متابعة النمو", "Growth checks"], ["وزن وطول في كل زيارة.", "Weight and height at every visit."], { cls: ["raised"] })),
        cardCol(card("heart", ["كشف بهدوء", "Gentle visits"], ["وقت كافي علشان طفلك يطمّن.", "Enough time for your child to feel at ease."], { cls: ["raised"] })),
      ], d({ gap: 5, mt: 4 })),
    ])],
  // soft: picture cards for each treatment.
  ["derma_treatments", T("علاجات الجلدية والتجميل", "Dermatology and cosmetic treatments"), "services", "derma", ["جلدية", "تجميل", "derma", "ليزر"],
    sec({ anchor: "treatments", menu: T("العلاجات", "Treatments") }, d({ pt: 10, pb: 10, bg: { color: "soft" } }), [
      row("1", [head(["العلاجات", "Treatments"], ["بشرة صحية بخطة مناسبة ليك", "Healthy skin with a plan for you"])]),
      row("1-1-1", [
        cardCol(card("sparkle", ["تنظيف البشرة", "Skin cleansing"], ["جلسة عميقة مناسبة لنوع بشرتك.", "A deep session suited to your skin type."], { cls: ["raised"] }, "skin"), { cls: ["lift"] }),
        cardCol(card("bolt", ["ليزر", "Laser"], ["بعد كشف وتقييم لنوع البشرة.", "After a skin assessment."], { cls: ["raised"] }, "clinic_room"), { cls: ["lift"] }),
        cardCol(card("leaf", ["علاج حب الشباب", "Acne care"], ["خطة علاج ومتابعة منتظمة.", "A plan with regular follow-up."], { cls: ["raised"] }, "reception"), { cls: ["lift"] }),
      ], d({ gap: 5 })),
    ])],
  // bold: the smile picture over a colour band, whitening / veneers / braces in tabs.
  ["dental_smile", T("تجميل الأسنان", "Smile makeover"), "services", "dental", ["أسنان", "dental", "تبييض", "تقويم"],
    sec({ anchor: "smile" }, { cls: ["split"], ...d({ pt: 10, pb: 10, bg: { color: "soft" } }) }, [
      row("1-1", [
        col([eyebrow("تجميل الأسنان", "Cosmetic dentistry"), h("h2", "ابتسامة طبيعية ومريحة", "A natural, comfortable smile", d({ fs: "4xl" })),
          el("tabs", { items: [
            { label: T("تبييض", "Whitening"), body: T("جلسة في العيادة بعد فحص الأسنان واللثة.", "An in-clinic session after a check of teeth and gums.") },
            { label: T("فينير", "Veneers"), body: T("تصميم الابتسامة قبل التنفيذ وموافقتك على الشكل.", "Smile design first; you approve the look.") },
            { label: T("تقويم", "Braces"), body: T("تقويم شفاف أو معدني حسب الحالة.", "Clear or metal braces depending on the case.") },
          ] })], d({ gap: 5 })),
        col([pic("smile", "1:1", { cls: ["raised"], ...d({ r: "xl" }) })], d({ valign: "center" })),
      ], d({ gap: 9, valign: "center" })),
    ])],
  // clean: four flat cards with big icons between thin lines.
  ["physio_conditions", T("حالات العلاج الطبيعي", "Physiotherapy conditions"), "services", "physio", ["علاج طبيعي", "physio", "ظهر", "رياضة"],
    sec({ anchor: "conditions" }, d({ pt: 10, pb: 10 }), [
      row("1-1", [
        col([eyebrow("بنعالج إيه", "What we treat"), h("h2", "ارجع لحركتك الطبيعية", "Get back to moving well", d({ fs: "4xl" }))], d({ gap: 4 })),
        col([pic("physio", "16:9", d({ r: "lg" }))], d({ valign: "center" })),
      ], d({ gap: 8, valign: "center" })),
      row("1-1-1-1", [
        cardCol(card("bone", ["آلام الظهر والرقبة", "Back and neck pain"], ["تقييم وتمارين وعلاج يدوي.", "Assessment, exercise and manual therapy."], { cls: ["flat"] })),
        cardCol(card("bolt", ["إصابات الملاعب", "Sports injuries"], ["تأهيل للرجوع للتمرين بأمان.", "Rehab to return to sport safely."], { cls: ["flat"] })),
        cardCol(card("users", ["بعد العمليات", "After surgery"], ["برنامج تأهيل بالتنسيق مع الجراح.", "A rehab plan with your surgeon."], { cls: ["flat"] })),
        cardCol(card("heart", ["كبار السن", "Older adults"], ["توازن وقوة ومنع السقوط.", "Balance, strength and fall prevention."], { cls: ["flat"] })),
      ], d({ gap: 6, mt: 4 })),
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
