// Clinical · closing CTA band (art-direction § 4.13): the page's ONE centred section, on the sunken surface (the footer below is the dark band) — a statement
// in display size, the CTA pair, and the hotline as a quiet line under it.
import type { Design } from "../types.ts";
import { col, ctas, d, h, p, row, sec, T } from "../dsl.ts";

export const cta: Design = {
  key: "clinical_cta_band",
  theme: "clinical",
  category: "cta",
  pattern: "statement",
  name: T("شريط الحجز الختامي", "Closing booking band"),
  tags: ["حجز", "دعوة", "واتساب", "cta", "booking", "whatsapp"],
  vertical: null,
  section: sec({ anchor: "cta", surface: "sunken" }, d({ pad: "airy", align: "center" }), [row("1", [col([
    h("h2", "ميعادك جاهز، {accent:احجزه} في دقيقة.", "Your slot is ready, {accent:book it} in a minute.", d({ maxw: 760 })),
    p("الحجز أونلاين مفتوح طول الوقت، والاستقبال بيأكد معاك في مواعيد العمل.", "Online booking is always open; reception confirms during opening hours.", d({ maxw: 560 })),
    ctas(),
  ], d({ gap: 6, align: "center", maxw: 880 }))])]),
};
