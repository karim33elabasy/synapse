// Bold · hero_price (art-direction § 4.2.5, recipe A): the offer IS the first screen. Phone-first: sticker eyebrow →
// a two-line H1 → the offer card right under it (price, struck old price, instalments, validity, WhatsApp filled) →
// the photo and what is included after the fold. Desktop: 7/5, the photo square at the end with the inclusions under it.
// Price, old price and date are EXAMPLES the clinic replaces (the note says so until it does).
import type { Design } from "../types.ts";
import { col, d, el, eyebrow, h, ifSells, ifSellsProps, row, sec, sellsItem, T, withFact } from "../dsl.ts";
import { EXAMPLE_NOTE, photo } from "./_kit.ts";

export const heroPrice: Design = {
  key: "bold_hero_price",
  theme: "bold",
  category: "hero",
  pattern: "hero_offer",
  name: T("هيرو السعر أولًا", "Price-first offer hero"),
  tags: ["هيرو", "عرض", "سعر", "إعلان", "تبييض", "hero", "offer", "price", "ads", "whitening"],
  vertical: "dental",
  section: sec({ anchor: "top" }, d({ pad: "normal" }, undefined, { pt: 5, pb: 8 }), [
    row("7-5", [
      col([
        // Fix round 4 (CRITIQUE4 P0-2): whitening named only while the clinic sells it (neutral smile copy otherwise); the
        // «clear price» variant only with prices AND whitening.
        ifSells(eyebrow("ابتسامتك", "Your smile"), "whitening", ["تبييض الأسنان", "Teeth whitening"]),
        withFact(h("h1", "ابتسامة أنضف | {accent:بعد كشف}.", "A cleaner smile, | {accent:after a check-up}."), [
          ["service:whitening+sold_price", ["تبييض الأسنان | {accent:بسعر واضح}.", "Teeth whitening, | {accent:one clear price}."]],
          ["service:whitening", ["تبييض الأسنان | {accent:بعد كشف}.", "Teeth whitening, | {accent:after a check-up}."]],
        ]),
        ifSellsProps(el("offer", {
          title: T("كشف وتنظيف وتلميع", "Exam, scaling and polishing"),
          price: 1800, old_price: 2500,
          until: "2027-01-31", note: EXAMPLE_NOTE,
        }), "whitening", { title: T("جلسة تبييض وتنظيف وتلميع", "Whitening session and scaling and polishing") }),
      ], d({ gap: 6 }, undefined, { gap: 5 }, { anim: "fade-up" })),
      col([
        photo("ySYocl8xMj4", { ar: "1:1", phoneAr: "16:9", tabletAr: "21:9" }),
        el("list", { icon: "check", items: [
          sellsItem({ text: T("كشف ولون الأسنان قبل وبعد بجدول الألوان", "A check-up and your shade measured before and after") }, "whitening"),
          sellsItem({ text: T("حماية اللثة قبل الجلسة", "Gum protection before the session") }, "whitening"),
          sellsItem({ text: T("الجلسة حوالي ساعة مع الطبيب", "About an hour, with the dentist") }, "whitening"),
        ] }, { cls: ["hairline-list"] }),
      ], d({ gap: 5, valign: "start" })),
    ], d({ gap: 9 }, undefined, { gap: 7 })),
  ]),
};
