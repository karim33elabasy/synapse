// Clinical · dental variant of the home, for a practice led by one consultant: the doctor-led hero → the price list
// with instalments → the dentists → before/after (the clinic's own consented pairs; a checklist stands in until then)
// → booking → patients' words → FAQ → branches → CTA band. Surfaces alternate so no two neighbours merge.
import { bookingSec } from "../template.ts";
import { siteTemplate } from "./_site.ts";
import { heroDoctor } from "./hero_doctor.ts";
import { servicesList } from "./services_list.ts";
import { doctors } from "./doctors.ts";
import { beforeAfter } from "./before_after.ts";
import { testimonials } from "./testimonials.ts";
import { faq } from "./faq.ts";
import { contact } from "./contact.ts";
import { cta } from "./cta.ts";

export const dental = siteTemplate({
  key: "clinical_dental", position: 14, vertical: "dental",
  name: ["عيادة — عيادة أسنان", "Clinical — dental practice"],
  description: ["لعيادة أسنان باستشاري مسؤول: الدكتور في أول الصفحة، قائمة أسعار بالتقسيط، قبل وبعد بموافقة المرضى، حجز، فروع.",
    "For a consultant-led dental practice: the doctor first, a price list with instalments, consented before/after, booking, branches."],
  home: [heroDoctor, servicesList, doctors, beforeAfter, bookingSec(undefined, "sunken"), testimonials, faq, contact, cta],
  pages: [],
  footer: ["عيادة أسنان بمواعيد مسبقة، خطة علاج مكتوبة، وتقسيط على 6 شهور.", "A dental practice by appointment, written plans and 6-month instalments."],
  header: { util: true, whatsapp: true },
});
