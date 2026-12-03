// Warm · physiotherapy variant of the home: the statement hero with the equipment wall → the programme from the first
// assessment to the last session → the price list with instalments → the lead specialist → patients' words → numbers
// and promises → booking → session FAQ → branches → CTA band. Surfaces alternate so no two neighbours merge.
import { bookingSec } from "../template.ts";
import { siteTemplate } from "./_site.ts";
import { heroPhysio } from "./hero_physio.ts";
import { phyFaq, phyProgramme, phyReviews } from "./landings.ts";
import { servicesList } from "./services_list.ts";
import { doctorsSpotlight } from "./doctors_spotlight.ts";
import { statsTrust } from "./stats_trust.ts";
import { contact } from "./contact.ts";
import { cta } from "./cta.ts";

export const physio = siteTemplate({
  key: "warm_physio", position: 16, vertical: "physio",
  name: ["دافي — علاج طبيعي", "Warm — physiotherapy"],
  description: ["لمراكز العلاج الطبيعي: جملة واحدة وصورة الأجهزة، البرنامج من التقييم لآخر جلسة، أسعار الجلسات بالتقسيط، الأخصائي، كلام المرضى.",
    "For physiotherapy centres: one statement and the equipment, the programme from assessment to last session, session prices in instalments, the specialist, patients' words."],
  home: [heroPhysio, phyProgramme, servicesList, doctorsSpotlight, phyReviews, statsTrust, bookingSec(undefined, "sunken"), phyFaq, contact, cta],
  pages: [],
  footer: ["مركز علاج طبيعي بمواعيد مسبقة، خطة مكتوبة، وتمارين للبيت.", "A physiotherapy centre by appointment, a written plan and home exercises."],
  header: { whatsapp: true, cta: { ar: "احجز تقييم", en: "Book an assessment" } },
});
