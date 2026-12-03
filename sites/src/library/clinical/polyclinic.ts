// Clinical · multi-specialty polyclinic variant of the home: statement hero with specialties and a reception photo →
// price list by specialty → doctor rows → numbers and standards → booking → reviews → branches → FAQ → CTA band.
import { bookingSec } from "../template.ts";
import { siteTemplate } from "./_site.ts";
import { heroPolyclinic } from "./hero_polyclinic.ts";
import { servicesList } from "./services_list.ts";
import { doctors } from "./doctors.ts";
import { statsTrust } from "./stats_trust.ts";
import { testimonials } from "./testimonials.ts";
import { contact } from "./contact.ts";
import { faq } from "./faq.ts";
import { cta } from "./cta.ts";

export const polyclinic = siteTemplate({
  key: "clinical_polyclinic", position: 12, vertical: "general",
  name: ["عيادة — مجمع عيادات", "Clinical — polyclinic"],
  description: ["لمجمع العيادات والمراكز متعددة التخصصات: التخصصات في أول الصفحة، قائمة أسعار، أطباء بالحجز، أرقام واعتمادات، فروع.",
    "For polyclinics and multi-specialty centres: specialties first, a price list, doctors with booking, numbers and standards, branches."],
  home: [heroPolyclinic, servicesList, doctors, statsTrust, bookingSec(undefined, "sunken"), testimonials, contact, faq, cta],
  pages: [],
  footer: ["مجمع عيادات بتخصصات كتير، ملف طبي واحد، ومواعيد مسبقة.", "A polyclinic with many specialties, one medical file and appointments."],
  header: { util: true, whatsapp: true },
});
