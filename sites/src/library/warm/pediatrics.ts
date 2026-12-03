// Warm · pediatrics variant of the home: children's hero (picture first) → the first visit step by step → services
// as tiles → doctors → parents' words → the first-year package → numbers and promises → booking → FAQ → branches → CTA.
import { bookingSec } from "../template.ts";
import { siteTemplate } from "./_site.ts";
import { faqRuled } from "./home.ts";
import { heroPediatric } from "./hero_pediatric.ts";
import { firstVisit } from "./first_visit.ts";
import { services } from "./services.ts";
import { doctors } from "./doctors.ts";
import { testimonials } from "./testimonials.ts";
import { offer } from "./offer.ts";
import { statsTrust } from "./stats_trust.ts";
import { contact } from "./contact.ts";
import { cta } from "./cta.ts";

export const pediatrics = siteTemplate({
  key: "warm_pediatrics", position: 13, vertical: "pediatrics",
  name: ["دافي — عيادة أطفال", "Warm — children's clinic"],
  description: ["لعيادات الأطفال: صورة ركن أطفال حقيقي من غير وشوش، أول زيارة خطوة بخطوة، باقة متابعة السنة الأولى بالتقسيط، كلام الأهالي.",
    "For children's clinics: a real children's corner (no faces), the first visit step by step, a first-year package with instalments, parents' words."],
  home: [heroPediatric, services, firstVisit, testimonials, doctors, offer, statsTrust, bookingSec(undefined, "sunken"), faqRuled, contact, cta],
  pages: [],
  footer: ["عيادة أطفال بمواعيد مسبقة، وقت كافي، ومتابعة على واتساب.", "A children's clinic by appointment, with time and WhatsApp follow-up."],
  header: { whatsapp: true, cta: { ar: "احجز كشف", en: "Book a visit" } },
});
