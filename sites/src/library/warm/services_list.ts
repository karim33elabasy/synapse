// Warm · price list (list_ruled): stacked header, then a 7/5 split — every service as a ruled row with its «يبدأ من»
// price at the start, a softly framed shelf photo with a note on prices and instalments at the end.
import type { Design } from "../types.ts";
import { col, d, el, p, row, sec, stackHead, T } from "../dsl.ts";
import { pic } from "./_pics.ts";

export const servicesList: Design = {
  key: "warm_services_prices",
  theme: "warm",
  category: "services",
  pattern: "list_ruled",
  name: T("الخدمات بأسعارها مع صورة", "Services with prices and a photo"),
  tags: ["خدمات", "أسعار", "قائمة", "تقسيط", "services", "prices", "list"],
  vertical: null,
  section: sec({ anchor: "prices", menu: T("الأسعار", "Prices") }, d({ pad: "normal" }), [
    stackHead(["الأسعار", "Prices"], ["أسعار {accent:واضحة} من الأول.", "{accent:Clear} prices from the start."]),
    row("7-5", [
      col([el("services", { variant: "list_ruled", installments: T("تقسيط متاح", "Instalments available") })]),
      col([
        pic("IZSiqU7CwEA", { ar: "4:5", mask: "blob", phoneAr: "4:3", plate: "rings" }),
        p("السعر المكتوب هو بداية الخدمة. بعد الكشف بنقولك السعر النهائي، وتقدر تقسّط العلاجات الطويلة.",
          "The price shown is where a service starts. After the check-up we tell you the final price, and longer treatments can be paid in instalments."),
        el("button", { label: T("اسأل عن سعر", "Ask about a price"), link: "@whatsapp", variant: "outline", size: "md", fallback: true }),
      ], d({ gap: 5 }, undefined, undefined, { cls: ["sticky-intro"] })),
    ], d({ gap: 11, mt: 8 }, undefined, { gap: 7, mt: 6 })),
  ]),
};
