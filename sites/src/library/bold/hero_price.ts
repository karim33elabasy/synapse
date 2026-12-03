// Bold · hero_price (art-direction § 4.2.5, recipe A): the offer IS the first screen. Phone-first: sticker eyebrow →
// a two-line H1 → the offer card right under it (price, struck old price, instalments, validity, WhatsApp filled) →
// the photo and what is included after the fold. Desktop: 7/5, the photo square at the end with the inclusions under it.
// Price, old price and date are EXAMPLES the clinic replaces (the note says so until it does).
import type { Design } from "../types.ts";
import { col, d, el, eyebrow, h, row, sec, T } from "../dsl.ts";
import { EXAMPLE_NOTE, photo } from "./_kit.ts";

export const heroPrice: Design = {
  key: "bold_hero_price",
  theme: "bold",
  category: "hero",
  pattern: "hero_offer",
  name: T("هيرو السعر أولًا", "Price-first offer hero"),
  tags: ["هيرو", "عرض", "سعر", "تقسيط", "إعلان", "تبييض", "hero", "offer", "price", "instalments", "ads", "whitening"],
  vertical: "dental",
  section: sec({ anchor: "top" }, d({ pad: "normal" }, undefined, { pt: 5, pb: 8 }), [
    row("7-5", [
      col([
        eyebrow("عرض ديسمبر · خصم 28%", "December offer · 28% off"),
        h("h1", "تبييض الأسنان بالليزر | {accent:بسعر واضح}.", "Laser teeth whitening, | {accent:one clear price}."),
        el("offer", {
          title: T("جلسة تبييض + تنظيف وتلميع", "Whitening session + scaling and polishing"),
          price: 1800, old_price: 2500,
          installments: T("أو 3 دفعات × 600 ج.م بدون فوايد — valU · InstaPay · كاش", "or 3 × 600 EGP, no interest — valU · InstaPay · cash"),
          until: "2027-01-31", note: EXAMPLE_NOTE,
        }),
      ], d({ gap: 6 }, undefined, { gap: 5 }, { anim: "fade-up" })),
      col([
        photo("ySYocl8xMj4", { ar: "1:1", phoneAr: "16:9", tabletAr: "21:9" }),
        el("list", { icon: "check", items: [
          { text: T("كشف ولون الأسنان قبل وبعد بجدول الألوان", "A check-up and your shade measured before and after") },
          { text: T("حماية اللثة قبل الجلسة", "Gum protection before the session") },
          { text: T("الجلسة حوالي ساعة مع الطبيب", "About an hour, with the dentist") },
        ] }, { cls: ["hairline-list"] }),
      ], d({ gap: 5, valign: "start" })),
    ], d({ gap: 9 }, undefined, { gap: 7 })),
  ]),
};
