// Clinical · header (art-direction § 4.1): the utility bar (branches, hotline, language) over a bar with the wordmark,
// up to six links, WhatsApp (outline) and the one filled «احجز موعد». Sticky; phone: logo, CTA and the menu sheet.
import type { Design } from "../types.ts";
import { header, T } from "../dsl.ts";

export const headerUtil: Design = {
  key: "clinical_header_util",
  theme: "clinical",
  category: "header",
  pattern: "bar",
  name: T("هيدر بشريط معلومات", "Header with a utility bar"),
  tags: ["هيدر", "قائمة", "header", "menu", "nav"],
  vertical: null,
  section: header({ util: true, whatsapp: true }),
};
