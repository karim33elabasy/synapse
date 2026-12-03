// Bold · landing header (art-direction § 4.1, shared landing rules): logo + WhatsApp + the one filled «احجز العرض» — no
// menu, no language switch, no utility bar, so an ad visitor has nowhere to leak to. Sticky; on phone the action bar
// carries call / WhatsApp / book.
import type { Design } from "../types.ts";
import { header, T } from "../dsl.ts";

export const headerLanding: Design = {
  key: "bold_header_landing",
  theme: "bold",
  category: "header",
  pattern: "bar_minimal",
  name: T("هيدر صفحة الإعلان (من غير قائمة)", "Landing header (no menu)"),
  tags: ["هيدر", "إعلان", "واتساب", "header", "landing", "whatsapp"],
  vertical: null,
  section: header({ menu: "none", whatsapp: true, call: false, langs: false, cta: T("احجز العرض", "Book the offer"), cta_link: "@book" }),
};
