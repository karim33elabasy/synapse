// Bold designs (spec 026). Library agents: add one file per design next to these and list it here.
//
// `DESIGNS` and `home` feed the SQL seed (build_sql.ts) and stay the three reference designs until the integrator
// regenerates the seed: the full Bold library is `NEXT_DESIGNS`, its home `NEXT_HOME`, the ad landing pages and the
// thank-you page `LANDINGS` (see NEEDS.md for the switch).
import type { Design } from "../types.ts";
import { hero } from "./hero.ts";
import { services } from "./services.ts";
import { doctors } from "./doctors.ts";
import { heroPrice } from "./hero_price.ts";
import { heroBa } from "./hero_ba.ts";
import { heroDoctor } from "./hero_doctor.ts";
import { heroCountdown } from "./hero_countdown.ts";
import { offerSingle } from "./offer_single.ts";
import { offerPackages } from "./offer_packages.ts";
import { offerTable } from "./offer_table.ts";
import { baPairs } from "./ba_pairs.ts";
import { baBand } from "./ba_band.ts";
import { servicesBento } from "./services_bento.ts";
import { doctorsRows } from "./doctors_rows.ts";
import { doctorsSpotlight } from "./doctors_spotlight.ts";
import { trustReviews } from "./trust_reviews.ts";
import { trustBand } from "./trust_band.ts";
import { faqObjections } from "./faq_objections.ts";
import { contactWhatsapp } from "./contact_whatsapp.ts";
import { ctaStrip } from "./cta_strip.ts";
import { headerLanding } from "./header_landing.ts";
import { footerOffer } from "./footer_offer.ts";
export { home } from "./home.ts";
export { homeNext as NEXT_HOME } from "./home_next.ts";
export { LANDINGS } from "./landings.ts";

export const DESIGNS: Design[] = [hero, services, doctors];

/** The whole Bold library: the three reference designs + the Bold set (heroes, offers, before / after, trust, FAQ,
 * contact, CTA, header, footer). */
export const NEXT_DESIGNS: Design[] = [
  hero, heroPrice, heroBa, heroDoctor, heroCountdown,
  offerSingle, offerPackages, offerTable,
  baPairs, baBand, trustReviews, trustBand,
  services, servicesBento, doctors, doctorsRows, doctorsSpotlight,
  faqObjections, contactWhatsapp, ctaStrip, headerLanding, footerOffer,
];
