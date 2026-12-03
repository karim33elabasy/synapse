// Warm · closing CTA band: the page's ONE centred section, on the deep-sage band — a friendly statement with the
// hand-drawn underline on one word, the CTA pair.
import type { Design } from "../types.ts";
import { col, ctas, d, h, p, row, sec, T } from "../dsl.ts";

export const cta: Design = {
  key: "warm_cta_band",
  theme: "warm",
  category: "cta",
  pattern: "statement",
  name: T("شريط الدعوة الختامي", "Closing invitation band"),
  tags: ["حجز", "دعوة", "واتساب", "cta", "booking", "whatsapp"],
  vertical: null,
  section: sec({ anchor: "cta", surface: "dark" }, d({ pad: "airy", align: "center" }), [row("1", [col([
    h("h2", "مستنيينكم | {accent:على راحتكم}.", "We look forward to seeing you, | {accent:at your pace}.", d({ maxw: 760 })),
    p("احجزوا أونلاين أو ابعتوا على واتساب، وإحنا نأكد الميعاد معاكم.", "Book online or message us on WhatsApp, and we confirm with you.", d({ maxw: 560 })),
    ctas("احجز زيارة", "Book a visit"),
  ], d({ gap: 6, align: "center", maxw: 880 }))])]),
};
