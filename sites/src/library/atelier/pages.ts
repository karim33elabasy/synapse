// Atelier · the inner pages of the whole-site template (about, services, doctors, contact): each opens with a compact
// statement head (its own H1, no picture), then library designs of the theme in a rhythm that never repeats a
// composition, and at most one centred section (the closing band).
import { factH1 } from "../sell.ts";
import type { Item } from "../dsl.ts";
import { col, d, eyebrow, h, headless, lead, row, sec } from "../dsl.ts";
import { sitePage } from "./kit.ts";
import { services } from "./services.ts";
import { servicesIndex } from "./services_index.ts";
import { doctors } from "./doctors.ts";
import { doctorsLetter } from "./doctors_letter.ts";
import { offerCard } from "./offer_card.ts";
import { trustReviews } from "./trust_reviews.ts";
import { trustResults } from "./trust_results.ts";
import { trustLedger } from "./trust_ledger.ts";
import { faqSplit } from "./faq_split.ts";
import { contactVisit } from "./contact_visit.ts";
import { contentSteps } from "./content_steps.ts";
import { contentQuote } from "./content_quote.ts";
import { ctaBand } from "./cta_band.ts";

/** The head of an inner page: eyebrow, the page's H1 with one accent word, one lead line. Start-aligned, no picture. */
const pageHead = (anchor: string, eb: [string, string], title: [string, string], intro: [string, string]): Item =>
  sec({ anchor }, d({ pad: "normal" }, undefined, { pt: 6, pb: 6 }), [row("8-4", [col([
    eyebrow(eb[0], eb[1]), h("h1", title[0], title[1]), lead(intro[0], intro[1]),
  ], d({ gap: 5 }, undefined, { gap: 4 }, { anim: "fade-up" })), col([])])]);

export const about = sitePage("about", ["عن العيادة", "About"], ["إزاي بنشتغل، ومين هيتابعك، وليه تطمن.", "How we work, who will care for you, and why you can trust us."], [
  pageHead("about-top", ["عن {clinic}", "About {clinic}"], ["عيادة {accent:هادية}، بمواعيد.", "A {accent:quiet} clinic, by appointment."],
    ["الزيارة بميعاد، واسأل عن أي حاجة قبل ما تمشي.", "Visits are by appointment; ask anything before you leave."]),
  contentQuote, doctorsLetter, trustLedger, contentSteps, trustReviews, ctaBand,
]);

export const servicesPage = sitePage("services", ["الخدمات والأسعار", "Services and prices"], ["أسعار البداية لكل خدمة وخطوات العلاج.", "Starting prices and the treatment steps."], [
  factH1(pageHead("services-top", ["الخدمات والأسعار", "Services and prices"], ["اعرف {accent:السعر} قبل ما تحجز.", "Know the {accent:price} before you book."],
    ["كل خدمة وخطواتها. السعر النهائي بيتحدد بعد الكشف، قبل أي خطوة.", "Our treatments and their steps. The final price is set after the exam, before any step."]),
    ["كل خدمة | {accent:بخطواتها}.", "Our treatments, | {accent:step} by step."], "prices", ["اعرف {accent:السعر} قبل ما تحجز.", "Know the {accent:price} before you book."]),
  { ...servicesIndex, section: headless(servicesIndex.section) }, offerCard, contentSteps, faqSplit, ctaBand,
]);

export const doctorsPage = sitePage("doctors", ["الأطباء", "Doctors"], ["الأطباء بأسمائهم وتخصصاتهم، واحجز مع اللي يناسبك.", "Our doctors by name and speciality; book with the one who suits you."], [
  pageHead("doctors-top", ["الفريق الطبي", "The medical team"], ["هتعرف {accent:مين} هيعالجك.", "Know {accent:who} will treat you."],
    ["كل دكتور بتخصصه وشهادته. اختار اللي يناسب حالتك، أو اسألنا ونرشحلك.", "Each doctor with their speciality and degree. Choose, or ask us to suggest one."]),
  doctors, doctorsLetter, trustResults, ctaBand,
]);

export const contactPage = sitePage("contact", ["تواصل معنا", "Contact"], ["الفروع والمواعيد والاتجاهات، وواتساب كل فرع.", "Branches, hours, directions and each branch's WhatsApp."], [
  pageHead("contact-top", ["تواصل معنا", "Contact"], ["كلّمنا {accent:بالطريقة} اللي تريحك.", "Reach us {accent:the way} you prefer."],
    ["مكالمة، رسالة، أو زيارة للفرع. بنرد في مواعيد العيادة.", "A call, a message or a visit to the branch. We answer during clinic hours."]),
  contactVisit, faqSplit,
]);

export const PAGES = [about, servicesPage, doctorsPage, contactPage];
export { services };
