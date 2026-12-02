// The three templates re-authored as builder v2 trees (spec 025): same pages and goals as the v1 templates (general,
// dental, landing offer), rebuilt with backgrounds, rows / columns and cards from the section library. Ids are fixed
// per page (deterministic seed for `site_templates`).

import type { Template } from "./index.ts";
import type { Node, PageDraftV2 } from "../catalog.ts";
import { LIBRARY_V2 } from "../library/index.ts";
import { col, d, el, h, head, p, row, sec, T, withIds } from "../library/dsl.ts";
import type { Item } from "../library/dsl.ts";
import v1general from "./v1/general.json" with { type: "json" };

const privacyBody = (v1general as unknown as { pages: { slug: string; draft: { sections: { type: string; content: { body: Record<string, string> } }[] } }[] })
  .pages.find((x) => x.slug === "privacy")!.draft.sections.find((s) => s.type === "text")!.content.body;
const richEsc = (s: string) => s.replace(/([\\*_[\]()])/g, "\\$1");

const header = (cta: [string, string] | null): Item =>
  sec({}, { sticky: true }, [row("1", [col([el("header", { logo: true, menu: "auto", call: true, langs: true, ...(cta ? { cta: T(cta[0], cta[1]), cta_link: "@book" } : {}) })])])]);
const footer = (ar: string, en: string): Item =>
  sec({}, undefined, [row("1", [col([el("footer", { text: T(ar, en), hours: true })])])]);

function privacyPage(prefix: string) {
  const s = sec({ anchor: "privacy" }, d({ pt: 10, pb: 10 }), [row("1", [col([
    h("h1", "سياسة الخصوصية", "Privacy policy", d({ fs: "3xl" })),
    el("text", { text: { ar: richEsc(privacyBody.ar), en: richEsc(privacyBody.en) } }),
  ], d({ maxw: 760, gap: 5 }))])]);
  const draft: PageDraftV2 = { schema: 2, sections: [withIds(s, prefix)], page: { seo_title: T("سياسة الخصوصية", "Privacy policy") } };
  return { slug: "privacy", kind: "page" as const, title: T("سياسة الخصوصية", "Privacy policy"), draft };
}

/** A library section as it is (its ids are unique across the library), so the SQL seed can reference the row. */
const LIB = (key: string): Node => structuredClone(LIBRARY_V2.find((e) => e.key === key)!.section);
const LIB_ITEMS = new Proxy({} as Record<string, Node>, { get: (_, k: string) => LIB(k) });

function home(kind: "home" | "landing", items: (Item | Node)[], hdr: Item, ftr: Item | null, extra: Partial<PageDraftV2> = {}) {
  const counter = { i: 0 };
  const draft: PageDraftV2 = {
    schema: 2,
    header: withIds(hdr, "h", { i: 0 }),
    sections: items.map((x) => ("id" in x ? x : withIds(x, "s", counter))) as Node[],
    ...(ftr ? { footer: withIds(ftr, "f", { i: 0 }) } : {}),
    ...extra,
  };
  return { slug: "", kind, title: kind === "home" ? T("الرئيسية", "Home") : T("عرض خاص", "Special offer"), draft };
}

const about = (ar: [string, string], en: [string, string]): Item =>
  sec({ anchor: "about", menu: T("عن العيادة", "About") }, d({ pt: 10, pb: 10 }), [
    row("1-1", [
      col([el("badge", { text: T("عن العيادة", "About us"), tone: "soft" }), h("h2", ar[0], en[0]), p(ar[1], en[1], d({ fs: "lg", color: "muted" }))], d({ gap: 5, valign: "center" })),
      col([el("card", { icon: "heart", title: T("بنسمعك الأول", "We listen first"), text: T("نفهم شكوتك ونشرح الخيارات قبل أي خطوة.", "We understand your concern and explain the options first.") }),
        el("card", { icon: "calendar", title: T("ميعادك محترم", "Your time respected"), text: T("مواعيد مسبقة وتأكيد بالتليفون أو واتساب.", "Appointments, confirmed by phone or WhatsApp.") })], d({ gap: 5 })),
    ], d({ gap: 9 })),
  ]);

const general: Template = {
  key: "general",
  name: T("عيادة عامة", "General clinic"),
  description: T("موقع كامل: هيرو بأرقام العيادة، الخدمات، الأطباء، المواعيد والخريطة، الحجز، الأسئلة.", "A full site: hero with numbers, services, doctors, hours and map, booking, FAQ."),
  kind: "clinic", vertical: null, position: 1,
  theme: { palette: "teal", font: "cairo", corners: "round", style: "classic", buttons: "solid" },
  pages: [
    home("home", [
      LIB_ITEMS.hero_split_stats,
      about(["رعاية تثق فيها في {clinic}", "في {clinic} بنهتم إنك تفهم حالتك وخطة علاجك قبل أي خطوة. بنستقبلك في ميعادك، ونشرح بهدوء، ونتابع معاك بعد الزيارة."],
        ["Care you can trust at {clinic}", "At {clinic} we make sure you understand your condition and your plan before any step. We see you on time, explain calmly and follow up."]),
      LIB_ITEMS.services_cards,
      LIB_ITEMS.doctors_grid,
      LIB_ITEMS.stats_band,
      LIB_ITEMS.booking_split,
      LIB_ITEMS.faq_split,
      LIB_ITEMS.contact_map,
    ], header(["احجز", "Book"]), footer("نستقبلكم بمواعيد مسبقة، ونرد على الطلبات في أوقات العمل.", "Visits by appointment. We answer requests during opening hours.")),
    privacyPage("p"),
  ] as never,
};

const dental: Template = {
  key: "dental",
  name: T("عيادة أسنان", "Dental clinic"),
  description: T("موقع أسنان بهيرو متدرج، مميزات، علاجات بالأسعار، فريق، نتائج قبل وبعد، حجز.", "A dental site: gradient hero, features, treatments with prices, team, before / after, booking."),
  kind: "clinic", vertical: "dental", position: 2,
  theme: { palette: "blue", font: "tajawal", corners: "round", style: "bold", buttons: "solid" },
  pages: [
    home("home", [
      sec({ anchor: "top", tone: "dark" }, d({ pt: 11, pb: 11, bg: { grad: { from: "primary", to: "accent", angle: 135 } } }, undefined, { pt: 9, pb: 9 }), [
        row("2-1", [
          col([el("badge", { text: T("{clinic}", "{clinic}"), tone: "light", icon: "tooth" }),
            h("h1", "ابتسامتك تبدأ من هنا", "Your smile starts here"),
            p("علاج أسنان من غير خوف: فحص دقيق، خطة واضحة، وسعر تعرفه قبل ما نبدأ.", "Calm dental care: a careful check-up, a clear plan and a price you know before we start.", d({ fs: "lg" })),
            el("buttons", { items: [{ label: T("احجز فحصك", "Book a check-up"), link: "@book", variant: "white", size: "lg" }, { link: "@whatsapp", variant: "outline", size: "lg" }], fallback: true }, d({ mt: 3 })),
          ], d({ gap: 5, valign: "center" })),
          col([el("stats", { card: true, logo: true, animate: true, items: [{ kind: "doctors" }, { kind: "services" }, { kind: "branches" }] })], d({ valign: "center" })),
        ], d({ gap: 9 })),
      ]),
      LIB_ITEMS.features_icons,
      sec({ anchor: "services", menu: T("العلاجات", "Treatments") }, d({ pt: 10, pb: 10, bg: { color: "soft" } }), [
        row("1", [head(["العلاجات", "Treatments"], ["من التنظيف للزراعة والتقويم", "From cleaning to implants and braces"])]),
        row("1", [col([el("services", { items: "all", group_by_specialty: false })])]),
      ]),
      sec({ anchor: "visit" }, d({ pt: 10, pb: 10 }), [
        row("1", [head(["زيارتك الأولى", "Your first visit"], ["٣ خطوات بسيطة", "Three simple steps"])]),
        row("1-1-1", [
          col([el("icon", { name: "stethoscope", size: 32, shape: "circle" }), h("h3", "فحص كامل", "A full check-up"), p("وأشعة لو محتاج.", "And an X-ray when needed.")], d({ align: "center", gap: 3 })),
          col([el("icon", { name: "info", size: 32, shape: "circle" }), h("h3", "خطة وتكلفة", "A plan and a cost"), p("تختار براحتك من غير ضغط.", "You choose with no pressure.")], d({ align: "center", gap: 3 })),
          col([el("icon", { name: "smile", size: 32, shape: "circle" }), h("h3", "متابعة", "Follow-up"), p("بنتابع معاك لحد ما تطمن.", "We follow up until you are comfortable.")], d({ align: "center", gap: 3 })),
        ]),
      ]),
      LIB_ITEMS.doctors_grid,
      LIB_ITEMS.booking_split,
      LIB_ITEMS.faq_split,
      LIB_ITEMS.contact_map,
      LIB_ITEMS.cta_band,
    ], header(["احجز فحصك", "Book a check-up"]), footer("عيادة أسنان بمواعيد مسبقة. التعقيم والراحة أولًا.", "Dental care by appointment. Sterile, calm and on time.")),
    privacyPage("p"),
  ] as never,
};

const landing: Template = {
  key: "landing_offer",
  name: T("صفحة عرض لإعلان", "Offer landing page"),
  description: T("صفحة هبوط بهدف واحد: عرض بعدّ تنازلي، حجز، أسئلة، واتساب.", "A one-goal landing page: offer with countdown, booking, FAQ, WhatsApp."),
  kind: "landing", vertical: null, position: 3,
  theme: { palette: "coral", font: "cairo", corners: "round", style: "landing", buttons: "solid" },
  pages: [
    home("landing", [
      sec({ anchor: "top", tone: "dark" }, d({ pt: 11, pb: 11, align: "center", bg: { grad: { from: "primary", to: "accent", angle: 135 } } }, undefined, { pt: 9, pb: 9 }), [
        row("1", [col([
          el("badge", { text: T("عرض لفترة محدودة", "Limited-time offer"), tone: "light", icon: "star" }),
          h("h1", "زيارتك الأولى في {clinic} بسعر خاص", "Your first visit at {clinic}, at a special price", d({ maxw: 820 })),
          p("احجز دلوقتي واحصل على كشف وخطة علاج واضحة. الأماكن محدودة كل يوم.", "Book now for a check-up and a clear treatment plan. Places are limited each day.", d({ fs: "lg", maxw: 620 })),
          el("countdown", { until: "2027-12-31T23:59", label: T("العرض ينتهي خلال", "The offer ends in"), ended: T("انتهى العرض", "The offer has ended") }),
          el("buttons", { items: [{ label: T("احجز مكانك", "Claim your place"), link: "@book", variant: "white", size: "lg" }, { link: "@whatsapp", variant: "outline", size: "lg" }], fallback: true }),
        ], d({ gap: 5 }))]),
      ]),
      LIB_ITEMS.offer_countdown,
      LIB_ITEMS.booking_split,
      sec({ anchor: "services" }, d({ pt: 9, pb: 9 }, undefined, { hide: true }), [
        row("1", [head(null, ["اللي بنقدمه", "What we offer"])]),
        row("1", [col([el("services", { items: "all", group_by_specialty: false })])]),
      ]),
      LIB_ITEMS.doctors_grid,
      LIB_ITEMS.faq_split,
      sec({ anchor: "whatsapp" }, d({ pt: 8, pb: 8 }), [row("1", [col([el("whatsapp", { title: T("تفضّل واتساب؟", "Prefer WhatsApp?"), label: T("احجز عبر واتساب", "Book on WhatsApp"), text: T("مرحبًا، عايز أحجز العرض.", "Hello, I would like to book the offer.") })])])]),
      LIB_ITEMS.contact_map,
    ], header(null), footer("العرض لفترة محدودة ويخضع لتقييم الطبيب.", "Limited-time offer, subject to the doctor's assessment."), { page: { chrome: "minimal", seo_title: T("عرض الزيارة الأولى", "First visit offer") } }),
    privacyPage("p"),
  ] as never,
};

export const TEMPLATES_V2: Record<string, Template> = { general, dental, landing_offer: landing };
