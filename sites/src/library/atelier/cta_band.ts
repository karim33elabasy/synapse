// Atelier · the closing statement band (art-direction § 4.13): the page's ONE centred section, on the ink band — one
// Naskh line with a single accent word, the CTA pair and a small line about how fast the clinic answers.
import type { Design } from "../types.ts";
import { col, ctas, d, h, p, row, sec, T } from "../dsl.ts";

export const ctaBand: Design = {
  key: "atelier_cta_band",
  theme: "atelier",
  category: "cta",
  pattern: "statement",
  name: T("خاتمة بجملة واحدة على شريط غامق", "Closing line on the ink band"),
  tags: ["دعوة", "حجز", "خاتمة", "واتساب", "cta", "book", "closing", "whatsapp"],
  vertical: null,
  section: sec({ anchor: "next", surface: "dark" }, d({ pad: "airy", align: "center" }), [row("1", [col([
    h("h2", "أول خطوة {accent:رسالة}، | والباقي علينا.", "The first step is {accent:a message}; | we take it from there."),
    ctas("احجز موعدك", "Book your visit"),
    p("بنرد في مواعيد العيادة، ومش هنبعتلك أي رسايل دعاية.", "We answer during clinic hours, and we don't use your number for advertising.", d({ fs: "sm", color: "muted" })),
  ], d({ gap: 6, align: "center", maxw: 880 }))])]),
};
