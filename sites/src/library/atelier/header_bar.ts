// Atelier · site header (art-direction § 4.1 `bar`): the wordmark in Naskh at the start, four to six quiet links, the
// phone in Latin digits, WhatsApp and the one filled «احجز موعد» at the end; the phone gets a full-screen menu sheet.
import type { Design } from "../types.ts";
import { header, T } from "../dsl.ts";

export const headerBar: Design = {
  key: "atelier_header_bar",
  theme: "atelier",
  category: "header",
  pattern: "bar",
  name: T("هيدر هادي بزرار حجز واحد", "Quiet header with one book button"),
  tags: ["هيدر", "قائمة", "header", "menu", "navigation"],
  vertical: null,
  section: header({ cta: T("احجز موعد", "Book a visit") }),
};
