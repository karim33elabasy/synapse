// Warm designs (spec 026). One file per design, listed here in picker order; `home` is the theme's whole-site template
// (home + inner pages). TEMPLATES and LANDINGS are this theme's extra templates for the integrator to wire into
// THEME_TEMPLATES / PAGE_TEMPLATES (see NEEDS.md).
import type { Design } from "../types.ts";
import { tablet2 } from "./_tab.ts";
import { hero } from "./hero.ts";
import { heroPediatric } from "./hero_pediatric.ts";
import { heroPhysio } from "./hero_physio.ts";
import { services } from "./services.ts";
import { servicesList } from "./services_list.ts";
import { doctors } from "./doctors.ts";
import { doctorsSpotlight } from "./doctors_spotlight.ts";
import { offer } from "./offer.ts";
import { testimonials } from "./testimonials.ts";
import { firstVisit } from "./first_visit.ts";
import { statsTrust } from "./stats_trust.ts";
import { faq } from "./faq.ts";
import { contact } from "./contact.ts";
import { cta } from "./cta.ts";
import { headerBar } from "./header.ts";
import { footerSunken } from "./footer.ts";
import { home } from "./home.ts";
import { pediatrics } from "./pediatrics.ts";
import { physio } from "./physio.ts";
export { home } from "./home.ts";
export { LANDINGS } from "./landings.ts";

export const DESIGNS: Design[] = [
  hero, heroPediatric, heroPhysio, services, servicesList, doctors, doctorsSpotlight, offer, testimonials, firstVisit,
  statsTrust, faq, contact, cta, headerBar, footerSunken,
];
export const TEMPLATES = [home, pediatrics, physio];

for (const x of DESIGNS) tablet2(x.section);
