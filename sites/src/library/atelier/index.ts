// Atelier designs (spec 026). Library agents: add one file per design next to these and list it here.
// `home` is the theme's whole-site template (home, about, services, doctors, contact, privacy); `LANDINGS` are its two
// ad landing page templates (see NEEDS.md: index.ts adds them to PAGE_TEMPLATES).
import type { Design } from "../types.ts";
import { tablet } from "./kit.ts";
import { hero } from "./hero.ts";
import { heroStatement } from "./hero_statement.ts";
import { heroDoctor } from "./hero_doctor.ts";
import { heroOffer } from "./hero_offer.ts";
import { heroLead } from "./hero_lead.ts";
import { services } from "./services.ts";
import { servicesIndex } from "./services_index.ts";
import { doctors } from "./doctors.ts";
import { doctorsLetter } from "./doctors_letter.ts";
import { offerCard } from "./offer_card.ts";
import { trustReviews } from "./trust_reviews.ts";
import { trustResults } from "./trust_results.ts";
import { trustLedger } from "./trust_ledger.ts";
import { faqSplit } from "./faq_split.ts";
import { contactBranches, contactVisit } from "./contact_visit.ts";
import { contentSteps } from "./content_steps.ts";
import { contentQuote } from "./content_quote.ts";
import { offerSkin } from "./offer_skin.ts";
import { ctaBand } from "./cta_band.ts";
import { headerBar } from "./header_bar.ts";
import { footerPaper } from "./footer_paper.ts";
export { home } from "./home.ts";
export { LANDINGS } from "./landings.ts";

export const DESIGNS: Design[] = [
  hero, heroStatement, heroDoctor, heroOffer, heroLead, services, servicesIndex, doctors, doctorsLetter, offerCard, offerSkin,
  trustReviews, trustResults, trustLedger, faqSplit, contactVisit, contactBranches, contentSteps, contentQuote, ctaBand, headerBar, footerPaper,
];
for (const x of DESIGNS) tablet(x.section);
