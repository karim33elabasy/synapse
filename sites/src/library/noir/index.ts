// Noir designs (spec 026). Library agents: add one file per design next to these and list it here.
import type { Design } from "../types.ts";
import { tablet } from "./kit.ts";
import { hero } from "./hero.ts";
import { heroOffer } from "./hero_offer.ts";
import { heroPortrait } from "./hero_portrait.ts";
import { heroPackage } from "./hero_package.ts";
import { services } from "./services.ts";
import { servicesLedger } from "./services_ledger.ts";
import { doctors } from "./doctors.ts";
import { doctorsCarousel } from "./doctors_carousel.ts";
import { offerBand } from "./offer_band.ts";
import { trustVoices } from "./trust_voices.ts";
import { trustSlider } from "./trust_slider.ts";
import { trustProof } from "./trust_proof.ts";
import { faqSplit } from "./faq_split.ts";
import { contactNight } from "./contact_night.ts";
import { contentLight } from "./content_light.ts";
import { ctaStatement } from "./cta_statement.ts";
import { headerOverlay } from "./header_overlay.ts";
import { footerDark } from "./footer_dark.ts";
export { home } from "./home.ts";
export { LANDINGS } from "./landings.ts";

export const DESIGNS: Design[] = [
  hero, heroOffer, heroPortrait, heroPackage, services, servicesLedger, doctors, doctorsCarousel, offerBand,
  trustVoices, trustSlider, trustProof, faqSplit, contactNight, contentLight, ctaStatement, headerOverlay, footerDark,
];
for (const x of DESIGNS) tablet(x.section);
