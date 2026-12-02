// Whole-page templates (spec 025 Phase C): a page made of library designs, added as a NEW page from the editor's
// Pages tab (the clinic's other pages are never touched). Home, about, services, doctors, contact, three offer
// landings and a thank-you page. Ids are re-minted by the editor on insert.

import type { I18n } from "../types.ts";
import type { Node, PageDraftV2 } from "../catalog.ts";
import { LIBRARY_ALL } from "./index.ts";
import { col, d, el, h, p, row, sec, T, withIds } from "./dsl.ts";
import type { Item } from "./dsl.ts";

export interface PageTemplate {
  key: string;
  name: I18n;
  description: I18n;
  kind: "page" | "landing";
  /** Suggested address (the editor adds a number when it is taken). */
  slug: string;
  title: I18n;
  /** Library keys of the sections, in order (for the picker's preview). */
  keys: string[];
  draft: PageDraftV2;
}

const lib = (key: string): Item => {
  const e = LIBRARY_ALL.find((x) => x.key === key);
  if (!e) throw new Error("library key " + key);
  return e.section as unknown as Item;
};

const thanks: Item = sec({ anchor: "thanks" }, d({ pt: 12, pb: 12, align: "center", bg: { grad: { from: "soft", to: "bg", angle: 180 } } }), [
  row("1", [col([
    el("icon", { name: "check", size: 64, shape: "circle" }),
    h("h1", "شكرًا، طلبك وصل", "Thank you, we got your request"),
    p("هنكلمك أو نبعتلك واتساب في مواعيد العمل علشان نأكد الميعاد. لو محتاج حاجة دلوقتي كلمنا.",
      "We will call or message you on WhatsApp during opening hours to confirm. Need something now? Call us.", d({ fs: "lg", color: "muted" })),
    el("buttons", { items: [{ label: T("ارجع للرئيسية", "Back to home"), link: "/", variant: "primary", size: "lg" }, { link: "@call", variant: "outline", size: "lg" }], fallback: true }),
  ], d({ gap: 5, maxw: 680 }))]),
]);

const aboutStory: Item = sec({ anchor: "story", menu: T("قصتنا", "Our story") }, d({ pt: 10, pb: 10 }), [
  row("1-1", [
    col([h("h1", "عن {clinic}", "About {clinic}"),
      p("اكتب هنا قصة العيادة: بدأت إمتى، وإيه اللي بيميزها، وإزاي بتهتم بالمرضى. خليك بسيط وصادق، من غير وعود بنتايج.",
        "Tell the clinic's story: when it started, what sets it apart and how it cares for patients. Keep it simple and honest, with no promised results.", d({ fs: "lg", color: "muted" }))], d({ gap: 5, valign: "center" })),
    col([el("image", { decorative: true, ratio: "4:3", fit: "cover" }, d({ r: "xl", sh: "lg" }))], d({ valign: "center" })),
  ], d({ gap: 9 })),
]);

function page(key: string, name: I18n, description: I18n, kind: "page" | "landing", slug: string, title: I18n, keys: (string | Item)[], extra: Partial<PageDraftV2> = {}): PageTemplate {
  const counter = { i: 0 };
  const sections = keys.map((k) => withIds(typeof k === "string" ? lib(k) : k, "t", counter)) as Node[];
  return { key, name, description, kind, slug, title, keys: keys.map((k) => (typeof k === "string" ? k : "")).filter(Boolean), draft: { schema: 2, sections, ...extra } };
}

export const PAGE_TEMPLATES: PageTemplate[] = [
  page("p_home", T("رئيسية كاملة", "Complete home"), T("هيرو، مميزات، خدمات، أطباء، أرقام، آراء، أسئلة، تواصل.", "Hero, features, services, doctors, numbers, reviews, FAQ, contact."),
    "page", "home-2", T("الرئيسية", "Home"),
    ["hero_image_end", "features_icons", "services_cards", "doctors_carousel", "stats_cards", "testimonials_wall", "faq_centered", "contact_map_hours", "cta_centered"]),
  page("p_about", T("عن العيادة", "About"), T("قصة العيادة، أرقام، اعتمادات، الفريق.", "The clinic's story, numbers, accreditations, the team."),
    "page", "about", T("عن العيادة", "About us"), [aboutStory, "stats_band", "certificates", "doctors_grid", "cta_split_card"]),
  page("p_services", T("الخدمات", "Services"), T("خدمات بالتخصص، خدمة مميزة، أسعار، خطوات.", "Services by specialty, a featured service, prices, steps."),
    "page", "services", T("الخدمات", "Services"), ["services_tabs", "services_featured", "services_prices", "steps_process", "cta_band"]),
  page("p_doctors", T("الأطباء", "Doctors"), T("الفريق، دكتور في الواجهة، تخصصات، حجز.", "The team, a doctor spotlight, specialties, booking."),
    "page", "doctors", T("الأطباء", "Doctors"), ["doctors_grid", "doctor_spotlight", "specialties_chips", "booking_split"]),
  page("p_contact", T("تواصل", "Contact"), T("خريطة ومواعيد وفروع، واتساب واتصال، فورم.", "Map, hours and branches, WhatsApp and call, a form."),
    "page", "contact", T("تواصل معنا", "Contact us"), ["contact_map_hours", "contact_whatsapp_band", "hero_center_form"]),
  page("p_offer_discount", T("عرض خصم بعدّاد", "Discount offer with countdown"), T("صفحة هبوط: هيرو بفورم، عدّاد، خطوات، أسئلة.", "Landing: hero with form, countdown, steps, FAQ."),
    "landing", "offer", T("عرض خاص", "Special offer"), ["hero_center_form", "offer_band_countdown", "steps_process", "faq_centered"]),
  page("p_offer_packages", T("عرض باقات", "Packages offer"), T("صفحة هبوط: هيرو، جدول أسعار، مقارنة، حجز.", "Landing: hero, price table, comparison, booking."),
    "landing", "packages", T("الباقات", "Packages"), ["hero_image_end", "price_table", "package_compare", "booking_split"]),
  page("p_offer_service", T("عرض خدمة واحدة", "Single-service offer"), T("صفحة هبوط: خدمة مميزة، نتائج، آراء، دعوة للحجز.", "Landing: featured service, results, reviews, call to action."),
    "landing", "service-offer", T("عرض الخدمة", "Service offer"), ["hero_video", "services_featured", "before_after_slider", "review_stars", "cta_centered"]),
  page("p_thanks", T("شكرًا", "Thank you"), T("بعد إرسال الفورم: تأكيد ورجوع للرئيسية. مخفية من جوجل.", "After a form: confirmation and back home. Hidden from Google."),
    "page", "thank-you", T("شكرًا", "Thank you"), [thanks], { page: { noindex: true } }),
];
