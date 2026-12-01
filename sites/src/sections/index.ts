// Section registry: type → renderer. A renderer returns null when its clinic data
// is empty, and the section is left out of the page (FR-010b).

import type { SectionRenderer } from "./common.ts";
import { hero } from "./hero.ts";
import { text } from "./text.ts";
import { services } from "./services.ts";
import { doctors } from "./doctors.ts";
import { hours } from "./hours.ts";
import { offer } from "./offer.ts";
import { faq } from "./faq.ts";
import { form } from "./form.ts";
import { whatsapp } from "./whatsapp.ts";
import { contact } from "./contact.ts";
import { footer } from "./footer.ts";
import { gallery } from "./gallery.ts";
import { booking } from "./booking.ts";
import { testimonials } from "./testimonials.ts";
import { beforeAfter } from "./before_after.ts";

export const RENDERERS: Record<string, SectionRenderer> = {
  hero,
  text,
  services,
  doctors,
  hours,
  offer,
  faq,
  form,
  whatsapp,
  contact,
  footer,
  gallery,
  booking,
  testimonials,
  before_after: beforeAfter,
};

/** Section types that get a link in the site menu (label = the section title). */
export const NAV_TYPES = ["services", "doctors", "hours", "offer", "faq", "form", "booking"];

/** Section types a "book" button leads to, in order of preference (booking first: it holds a request form too). */
export const BOOK_TYPES = ["booking", "form"];
