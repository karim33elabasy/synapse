// Noir · the inner pages of the whole-site template (about, services, doctors, contact): each opens with a compact
// two-weight statement head (its own H1, a thin line rule under it, no picture), then library designs of the theme in a
// rhythm that never repeats a composition, and one centred section at most (the closing statement).
import { factH1 } from "../sell.ts";
import type { Item } from "../dsl.ts";
import { col, d, el, eyebrow, eyebrowOnly, h, headless, lead, needs, p, row, sec, T } from "../dsl.ts";
import { sitePage } from "./kit.ts";
import { services } from "./services.ts";
import { servicesLedger } from "./services_ledger.ts";
import { doctors } from "./doctors.ts";
import { doctorsCarousel } from "./doctors_carousel.ts";
import { offerBand } from "./offer_band.ts";
import { trustVoices } from "./trust_voices.ts";
import { trustSlider } from "./trust_slider.ts";
import { trustProof } from "./trust_proof.ts";
import { faqSplit } from "./faq_split.ts";
import { contactNight } from "./contact_night.ts";
import { contentLight } from "./content_light.ts";
import { ctaStatement } from "./cta_statement.ts";

/** Fix round 3 (CRITIQUE3 T5): Noir takes appointments — the core booking card in Noir's skin (dark sunken band, thin /
 * bold heading). Its anchor gives the phone bar and the menu their «احجز» button. */
export const noirBooking: Item = sec({ anchor: "book", menu: T("احجز", "Book"), surface: "sunken" }, d({ pad: "normal" }), [
  row("5-7", [
    col([
      eyebrow("الحجز", "Booking"),
      h("h2", "احجز | **{accent:استشارتك}.**", "Book | **your {accent:consultation}.**"),
      p("اختار العلاج واليوم. الاستقبال بيأكد معاك الميعاد بمكالمة أو على واتساب.", "Pick the treatment and a day. Reception confirms by a call or on WhatsApp.", d({ color: "muted" })),
    ], d({ gap: 5 }, undefined, { gap: 4 })),
    col([el("booking", {})]),
  ], d({ gap: 11 }, undefined, { gap: 7 })),
]);

/** Fix round 6 (CRITIQUE6 P1-3): the booking block closing the doctors page, headed «احجز مع دكتورك». */
const noirBookingDoctor: Item = sec({ anchor: "book", menu: T("احجز", "Book"), surface: "sunken" }, d({ pad: "normal" }), [
  row("5-7", [
    col([
      h("h2", "احجز مع | **{accent:دكتورك}.**", "Book with | **your {accent:doctor}.**"),
      p("اختار الدكتور واليوم. الاستقبال بيأكد معاك الميعاد بمكالمة أو على واتساب.", "Pick the doctor and a day. Reception confirms by a call or on WhatsApp.", d({ color: "muted" })),
    ], d({ gap: 5 }, undefined, { gap: 4 })),
    col([el("booking", {})]),
  ], d({ gap: 11 }, undefined, { gap: 7 })),
]);

/** The head of an inner page: caps label, the page's thin / bold H1 with one champagne word, one lead line. */
const pageHead = (anchor: string, eb: [string, string], title: [string, string], intro: [string, string]): Item =>
  sec({ anchor }, d({ pad: "normal", rule: "bottom" }, undefined, { pt: 6, pb: 6 }), [row("1", [col([
    eyebrow(eb[0], eb[1]), h("h1", title[0], title[1]), lead(intro[0], intro[1]),
  ], d({ gap: 5 }, undefined, { gap: 4 }, { anim: "fade-up" }))])]);

export const about = sitePage("about", ["عن العيادة", "About"], ["إزاي بنشتغل، ومين هيتابعك، وليه تطمن.", "How we work, who treats you, and why you can trust us."], [
  pageHead("about-top", ["عن {clinic}", "About {clinic}"], ["عيادة بمواعيد، | **مش {accent:بطابور}.**", "By appointment, | **not by {accent:queue}.**"],
    ["الخطة بتتشرحلك قبل أي خطوة — اسأل عن أي حاجة.", "The plan is explained before any step — ask about anything."]),
  doctors, contentLight, trustProof, trustVoices, ctaStatement,
]);

export const servicesPage = sitePage("services", ["العلاجات والأسعار", "Treatments and prices"], ["العلاجات وأسعار البداية، والسعر النهائي بعد الكشف.", "Starting prices for every treatment; the final one in writing after the exam."], [
  factH1(pageHead("services-top", ["العلاجات والأسعار", "Treatments and prices"], ["كل علاج | **بسعره {accent:المكتوب}.**", "Every treatment | **with its {accent:written} price.**"],
    ["سعر البداية هنا، والسعر النهائي بيتحدد بعد الكشف قبل أي خطوة.", "Starting prices here; the final price is set after the exam, before any step."]),
    ["العلاجات | **بخطواتها {accent:كاملة}.**", "Treatments, | **step {accent:by} step.**"], "prices", ["كل علاج | **بسعر {accent:البداية}.**", "Every treatment | **with its {accent:starting} price.**"]),
  servicesLedger, offerBand, trustSlider, faqSplit, ctaStatement,
]);

export const doctorsPage = sitePage("doctors", ["الأطباء", "Doctors"], ["الأطباء بأسمائهم وتخصصاتهم.", "Our doctors by name and speciality."], [
  pageHead("doctors-top", ["الفريق الطبي", "The medical team"], ["إيد ثابتة | **وعين {accent:فنان}.**", "A steady hand | **and an {accent:artist's} eye.**"],
    ["كل دكتور بتخصصه وشهادته. اختار اللي يناسب حالتك، أو اسألنا ونرشحلك.", "Each doctor with their speciality and degree. Choose, or ask us to suggest one."]),
  // Fix round 4 (CRITIQUE4 P1-14): one H1; the spotlight keeps its eyebrow only, no CTA. Fix round 6: the booking block is headed.
  { ...doctors, section: eyebrowOnly(doctors.section) }, { ...doctorsCarousel, section: needs(doctorsCarousel.section, "doctors2") }, noirBookingDoctor, trustSlider,
]);

export const contactPage = sitePage("contact", ["تواصل معنا", "Contact"], ["الفروع والمواعيد والاتجاهات وواتساب كل فرع.", "Branches, hours, directions and each branch's WhatsApp."], [
  pageHead("contact-top", ["تواصل معنا", "Contact"], ["كلّمنا، | **أو {accent:تعالى}.**", "Call us, | **or {accent:come by}.**"],
    ["مكالمة أو زيارة بالحجز. بنرد في مواعيد العيادة.", "A call or a visit by appointment. We answer during clinic hours."]),
  contactNight, faqSplit,
]);

export const PAGES = [about, servicesPage, doctorsPage, contactPage];
