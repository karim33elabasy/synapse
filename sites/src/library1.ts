// Section library v1 (contracts/section-schema.md): the fixed, versioned section types and their fields. Kept in its
// own module so the v2 catalogue (catalog.ts) can build its widgets on it without an import cycle through schema.ts.

export type Field =
  | { k: "text"; max: number; multiline?: boolean }
  | { k: "bool" }
  | { k: "enum"; values: readonly string[] }
  | { k: "items"; max: number }
  | { k: "date" }
  | { k: "consent" }
  /** A media path of this site (`/media/<32 hex>.<webp|jpg|png>`), uploaded through the editor (R2 `media/<site>/…`). */
  | { k: "image" }
  /** A first name or initials (testimonials): short, no digits, no "@" (never a phone, a file number or an email). */
  | { k: "person"; max: number }
  /** Id of a recorded consent of this site (`site_consents`, a UUID); checked against the records when publishing. */
  | { k: "consent_ref" }
  | { k: "list"; max: number; of: Record<string, Field> };

const text = (max: number, multiline = false): Field => ({ k: "text", max, multiline });
const bool: Field = { k: "bool" };
const items = (max: number): Field => ({ k: "items", max });
const image: Field = { k: "image" };

export interface SectionSpec {
  version: number;
  fields: Record<string, Field>;
}

/** The fixed, versioned section library (phase 1). */
export const LIBRARY: Record<string, SectionSpec> = {
  hero: {
    version: 1,
    fields: {
      title: text(80),
      subtitle: text(200, true),
      button: { k: "enum", values: ["form", "whatsapp", "call"] },
      button_label: text(30),
      image,
    },
  },
  text: { version: 1, fields: { title: text(80), body: text(1200, true) } },
  services: {
    version: 1,
    fields: { title: text(80), intro: text(200, true), items: items(60), group_by_specialty: bool },
  },
  doctors: { version: 1, fields: { title: text(80), intro: text(200, true), items: items(60) } },
  hours: { version: 1, fields: { title: text(80), show_map_link: bool } },
  offer: {
    version: 1,
    fields: { title: text(80), body: text(300, true), note: text(120), until: { k: "date" } },
  },
  faq: {
    version: 1,
    fields: {
      title: text(80),
      items: { k: "list", max: 12, of: { question: text(120), answer: text(600, true) } },
    },
  },
  form: {
    version: 1,
    fields: {
      title: text(80),
      intro: text(200, true),
      ask_doctor: bool,
      ask_service: bool,
      ask_day: bool,
      button: text(30),
      consent: { k: "consent" },
    },
  },
  whatsapp: { version: 1, fields: { title: text(80), label: text(30), text: text(160) } },
  contact: { version: 1, fields: { title: text(80), call: bool, directions: bool } },
  footer: { version: 1, fields: { text: text(160, true) } },
  // Phase 2 (T040): pictures of the place and the work. No faces of patients: testimonials and before / after
  // (which need a recorded consent) are separate types, not this one.
  gallery: {
    version: 1,
    fields: {
      title: text(80),
      intro: text(200, true),
      images: { k: "list", max: 12, of: { src: image, alt: text(120) } },
    },
  },
  // Phase 3 (US9, T060): online booking with the request form inside as its fallback. `items` limits the doctors
  // offered ("all" or ids); what each doctor offers and when comes from the server, never from the page.
  booking: {
    version: 1,
    fields: { title: text(80), intro: text(200, true), items: items(60), button: text(30), consent: { k: "consent" } },
  },
  // Phase 2 (T040): what patients said. Text and a first name or initials only; an item is published only when the
  // owner ticked that the person agreed (`consented`); the publish check names any item without it.
  testimonials: {
    version: 1,
    fields: {
      title: text(80),
      intro: text(200, true),
      items: { k: "list", max: 12, of: { text: text(300, true), name: { k: "person", max: 20 }, treatment: text(40), consented: bool, example: bool } },
    },
  },
  // Phase 2 (T040): before / after pictures. Each pair needs a recorded consent (`site_consents`, kind before_after:
  // who recorded it, when, what it covers); the page shows the two pictures and the caption only, never the consent.
  before_after: {
    version: 1,
    fields: {
      title: text(80),
      intro: text(200, true),
      pairs: { k: "list", max: 8, of: { before: image, after: image, caption: text(120), consent: { k: "consent_ref" } } },
    },
  },
};

