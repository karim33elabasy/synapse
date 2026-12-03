// Noir · the whole-site template: home (cinematic hero under the overlay header → numbered treatments → the cinematic
// photo band → the doctor in the spotlight → the offer band → before / after → FAQ → branches → the centred closing
// statement), the four inner pages of pages.ts and privacy. One dark page, champagne used sparingly.
import { themeTemplate } from "../template.ts";
import { T } from "../dsl.ts";
import { hero } from "./hero.ts";
import { services } from "./services.ts";
import { doctors } from "./doctors.ts";
import { contentLight } from "./content_light.ts";
import { offerBand } from "./offer_band.ts";
import { trustSlider } from "./trust_slider.ts";
import { faqSplit } from "./faq_split.ts";
import { contactNight } from "./contact_night.ts";
import { ctaStatement } from "./cta_statement.ts";
import { PAGES } from "./pages.ts";
import { tablet } from "./kit.ts";

const base = themeTemplate({
  theme: "noir", key: "noir_home", position: 5,
  name: ["نوار — فخم", "Noir — luxury"],
  description: ["أسود وشامبين: هيرو سينمائي، عنوان رفيع وتقيل، علاجات مرقّمة، الطبيب في الضوء، وصفحات للعلاجات والأطباء والعيادة والتواصل.",
    "Black and champagne: a cinematic hero, a thin / bold headline, numbered treatments, the doctor in the spotlight, plus treatments, doctors, about and contact pages."],
  header: {
    variant: "overlay", menu: "custom", cta: T("احجز استشارة", "Book a consultation"),
    items: [
      { label: T("العلاجات", "Treatments"), link: "/services" }, { label: T("الأطباء", "Doctors"), link: "/doctors" },
      { label: T("العيادة", "The clinic"), link: "/about" }, { label: T("تواصل", "Contact"), link: "/contact" },
    ],
  },
  sections: [hero, services, contentLight, doctors, offerBand, trustSlider, faqSplit, contactNight, ctaStatement],
  footer: ["عيادة تجميل بمواعيد مسبقة: تصميم قبل التنفيذ، وسعر بيتقال قبل أي خطوة.", "Aesthetic care by appointment: design before treatment, the price said before any step."],
  footerOpts: { links: [{ label: T("الأسعار", "Prices"), link: "/services" }, { label: T("تواصل", "Contact"), link: "/contact" }] },
});

export const home = { ...base, pages: [tablet(base.pages[0]), ...PAGES, ...base.pages.slice(1)] };
