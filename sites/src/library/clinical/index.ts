// Clinical designs (spec 026). One file per design, listed here in picker order; `home` is the theme's whole-site
// template (home + inner pages). TEMPLATES and LANDINGS are this theme's extra templates for the integrator to wire
// into THEME_TEMPLATES / PAGE_TEMPLATES (see NEEDS.md).
import type { Design } from "../types.ts";
import { tablet2 } from "./_tab.ts";
import { hero } from "./hero.ts";
import { heroDoctor } from "./hero_doctor.ts";
import { heroPolyclinic } from "./hero_polyclinic.ts";
import { services } from "./services.ts";
import { servicesList } from "./services_list.ts";
import { doctors } from "./doctors.ts";
import { doctorsSpotlight } from "./doctors_spotlight.ts";
import { offer } from "./offer.ts";
import { testimonials } from "./testimonials.ts";
import { beforeAfter } from "./before_after.ts";
import { statsTrust } from "./stats_trust.ts";
import { faq } from "./faq.ts";
import { contact } from "./contact.ts";
import { cta } from "./cta.ts";
import { headerUtil } from "./header.ts";
import { footerDark } from "./footer.ts";
import { home } from "./home.ts";
import { polyclinic } from "./polyclinic.ts";
import { dental } from "./dental.ts";
import { internal } from "./internal.ts";
export { home } from "./home.ts";
export { LANDINGS } from "./landings.ts";

export const DESIGNS: Design[] = [
  hero, heroDoctor, heroPolyclinic, services, servicesList, doctors, doctorsSpotlight, offer, testimonials, beforeAfter,
  statsTrust, faq, contact, cta, headerUtil, footerDark,
];
export const TEMPLATES = [home, polyclinic, dental, internal];

for (const x of DESIGNS) tablet2(x.section);
