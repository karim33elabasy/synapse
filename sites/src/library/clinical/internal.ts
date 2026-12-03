// Clinical · internal-medicine variant of the home: the booking-first hero → the visit step by step with durations →
// the price list → the check-up package with instalments → the consultant → the other doctors → patients' words →
// cost FAQ → branches → CTA band. Surfaces alternate (plain / sunken / ruled) so no two neighbours merge.
import { siteTemplate } from "./_site.ts";
import { hero } from "./hero.ts";
import { imSteps } from "./landings.ts";
import { servicesList } from "./services_list.ts";
import { offer } from "./offer.ts";
import { doctorsSpotlight } from "./doctors_spotlight.ts";
import { doctors } from "./doctors.ts";
import { testimonials } from "./testimonials.ts";
import { faq } from "./faq.ts";
import { contact } from "./contact.ts";
import { cta } from "./cta.ts";

export const internal = siteTemplate({
  key: "clinical_internal", position: 15, vertical: "general",
  name: ["عيادة — باطنة وكشف عام", "Clinical — internal medicine"],
  description: ["لعيادات الباطنة والكشف العام: حجز في أول الصفحة، الزيارة خطوة بخطوة بمدتها، أسعار معلنة، باقة كشف بالتقسيط، الاستشاري.",
    "For internal medicine and GP clinics: booking first, the visit step by step with durations, published prices, a check-up package in instalments, the consultant."],
  home: [hero, imSteps, servicesList, offer, doctorsSpotlight, doctors, testimonials, faq, contact, cta],
  pages: [],
  footer: ["عيادة باطنة بمواعيد مسبقة، تحاليل في نفس المكان، ومتابعة على واتساب.", "An internal medicine clinic by appointment, on-site tests and WhatsApp follow-up."],
  header: { util: true, whatsapp: true },
});
