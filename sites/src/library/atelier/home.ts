// Atelier · the whole-site template: home (editorial hero → ruled services → doctors → the process → the offer →
// one patient's words → FAQ → branches → one centred closing band), the four inner pages of pages.ts and privacy.
// Rhythm: airy, normal (ruled), normal, ruled, normal, ruled, ruled, ruled, airy band (art-direction § 2.3).
import { themeTemplate } from "../template.ts";
import { T } from "../dsl.ts";
import { hero } from "./hero.ts";
import { services } from "./services.ts";
import { doctors } from "./doctors.ts";
import { contentSteps } from "./content_steps.ts";
import { offerCard } from "./offer_card.ts";
import { trustReviews } from "./trust_reviews.ts";
import { faqSplit } from "./faq_split.ts";
import { contactVisit } from "./contact_visit.ts";
import { ctaBand } from "./cta_band.ts";
import { PAGES } from "./pages.ts";
import { tablet } from "./kit.ts";

const base = themeTemplate({
  theme: "atelier", key: "atelier_home", position: 1,
  name: ["أتيليه — راقي وهادي", "Atelier — calm and refined"],
  description: ["تحريري: عنوان نسخ كبير، صورة بقوس، خدمات في قائمة بخطوط رفيعة، أطباء بصور طولية، وصفحات عن العيادة والخدمات والأطباء والتواصل.",
    "Editorial: a large Naskh headline, an arched photo, services as a ruled list, tall doctor portraits, plus about, services, doctors and contact pages."],
  header: {
    menu: "custom", cta: T("احجز موعد", "Book a visit"),
    items: [
      { label: T("الخدمات", "Services"), link: "/services" }, { label: T("الأطباء", "Doctors"), link: "/doctors" },
      { label: T("عن العيادة", "About"), link: "/about" }, { label: T("تواصل", "Contact"), link: "/contact" },
    ],
  },
  sections: [hero, services, doctors, contentSteps, offerCard, trustReviews, faqSplit, contactVisit, ctaBand],
  footer: ["عيادة بمواعيد مسبقة: خطة مكتوبة وسعر واضح قبل أي خطوة.", "By appointment: a written plan and a clear price before any step."],
  footerOpts: { links: [{ label: T("الأسعار", "Prices"), link: "/services" }, { label: T("تواصل", "Contact"), link: "/contact" }] },
});

export const home = { ...base, pages: [tablet(base.pages[0]), ...PAGES, ...base.pages.slice(1)] };
