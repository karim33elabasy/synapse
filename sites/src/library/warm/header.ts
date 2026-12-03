// Warm · header: a calm bar — round wordmark, a few links, WhatsApp (outline) and the one filled pill «احجز موعد».
import type { Design } from "../types.ts";
import { header, T } from "../dsl.ts";

export const headerBar: Design = {
  key: "warm_header_bar",
  theme: "warm",
  category: "header",
  pattern: "bar",
  name: T("هيدر هادي بزرار الحجز", "Calm header with a book button"),
  tags: ["هيدر", "قائمة", "header", "menu", "nav"],
  vertical: null,
  section: header({ whatsapp: true, cta: T("احجز زيارة", "Book a visit") }),
};
