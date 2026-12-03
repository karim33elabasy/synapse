// Bold · price strip CTA (the repeated CTA of a landing; art-direction § 4.13): a tight black strip that restates the
// offer in one heavy line and the WhatsApp + call pair at the end — start-aligned, so it can repeat mid-page without
// using the page's one centred section. Price and date are EXAMPLES the clinic replaces.
import type { Design } from "../types.ts";
import { btn, col, d, el, h, p, row, sec, T, orIf } from "../dsl.ts";

export const ctaStrip: Design = {
  key: "bold_cta_price_strip",
  theme: "bold",
  category: "cta",
  pattern: "strip",
  name: T("شريط السعر والحجز", "Price strip with booking"),
  tags: ["دعوة", "حجز", "عرض", "واتساب", "cta", "offer", "whatsapp", "strip"],
  vertical: null,
  section: sec({ anchor: "book-now", surface: "dark" }, d({ pad: "tight" }, undefined, { pt: 7, pb: 7 }), [
    row("8-4", [
      col([
        orIf(h("h2", "الخطوة الأولى كشف. {accent:احجز مكانك}.", "Start with a check-up. {accent:Claim your place}."), "page_price", ["سعر واضح قبل أي خطوة. {accent:احجز مكانك}.", "A clear price before any step. {accent:Claim your place}."]),
      ], d({ gap: 3 })),
      col([el("buttons", { items: [btn("احجز على واتساب", "Book on WhatsApp", "@whatsapp", "whatsapp_fill"), btn("اتصل", "Call", "@call", "outline")], fallback: true })], d({ valign: "center", align: "end" }, undefined, { align: "start" })),
    ], d({ gap: 7, valign: "center" }, undefined, { gap: 5 })),
  ]),
};
