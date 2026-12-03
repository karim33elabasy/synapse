// Bold · price table (art-direction § 4.6, recipe B): a sticky intro at the start (the price promise, the payment
// methods as text — valU, InstaPay, card, cash — and the CTA pair) and the clinic's own price list as heavy ruled rows
// at the end. Real prices only (the services widget); «اسأل عن السعر» where the clinic has none.
import type { Design } from "../types.ts";
import { col, ctas, d, el, eyebrow, h, row, sec, T } from "../dsl.ts";
import { fine } from "./_kit.ts";

export const offerTable: Design = {
  key: "bold_offer_price_table",
  theme: "bold",
  category: "offer",
  pattern: "price_table",
  name: T("جدول أسعار وطرق الدفع", "Price table with payment methods"),
  tags: ["أسعار", "جدول", "تقسيط", "دفع", "valU", "InstaPay", "prices", "table", "payment"],
  vertical: null,
  section: sec({ anchor: "prices", menu: T("الأسعار", "Prices") }, d({ pad: "normal" }), [
    row("4-8", [
      col([
        eyebrow("الأسعار", "Prices"),
        h("h2", "كل الأسعار، {accent:قبل} الكشف.", "Every price, {accent:before} the check-up."),
        el("insurance", { variant: "payments", items: [{ name: T("valU", "valU") }, { name: T("InstaPay", "InstaPay") }, { name: T("بطاقات بنكية", "Bank cards") }, { name: T("كاش", "Cash") }] }),
        ctas("احجز كشف", "Book a check-up", ["اسأل على واتساب", "Ask on WhatsApp"]),
        fine("الأسعار «تبدأ من» وبتتحدد بعد الكشف، وبتعرفها قبل أي خطوة.", "Prices are «from» and set after the check-up — you know them before any step."),
      ], d({ gap: 5 }, undefined, undefined, { cls: ["sticky-intro"] })),
      col([el("services", { variant: "list_ruled", installments: T("تقسيط متاح", "Instalments") })]),
    ], d({ gap: 11 }, undefined, { gap: 7 })),
  ]),
};
