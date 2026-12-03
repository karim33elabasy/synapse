// Clinical · price list (art-direction § 4.3 list_ruled + § 4.6 price table): a sticky intro at the start (title, how
// prices work, instalments, a WhatsApp question) with a small instruments photo; at the end every service as a ruled
// row — number, name, specialty, «يبدأ من» price, arrow. Phone: intro, then the rows (price under the name).
import type { Design } from "../types.ts";
import { col, d, el, eyebrow, h, p, row, sec, T } from "../dsl.ts";

export const servicesList: Design = {
  key: "clinical_services_prices",
  theme: "clinical",
  category: "services",
  pattern: "list_ruled",
  name: T("قائمة الخدمات بالأسعار", "Services price list"),
  tags: ["خدمات", "أسعار", "قائمة", "تقسيط", "services", "prices", "list", "instalments"],
  vertical: null,
  section: sec({ anchor: "prices", menu: T("الأسعار", "Prices") }, d({ pad: "normal", rule: "top" }), [
    row("4-8", [
      col([
        eyebrow("قائمة الأسعار", "Price list"),
        h("h2", "اعرف السعر {accent:قبل} ما تحجز.", "Know the price {accent:before} you book."),
        p("الأسعار دي بداية كل خدمة. السعر النهائي بيتحدد بعد الكشف، وبيتكتبلك قبل أي خطوة.",
          "These are starting prices. The final price is set after the check-up and written down for you before any step."),
        el("button", { label: T("اسأل عن سعر خدمة", "Ask about a price"), link: "@whatsapp", variant: "outline", size: "md", fallback: true }),
      ], d({ gap: 5 }, undefined, undefined, { cls: ["sticky-intro"] })),
      // Fix round 2: Clinical's signature «ledger» — the price list as a ruled ledger (heavy rules, numbered column, faint
      // alternate rows, tabular prices); no stock photo beside it (the BP-monitor shot read wrong for dental / derma).
      col([el("services", { variant: "list_ruled", installments: T("تقسيط متاح", "Instalments available") }, { cls: ["ledger"] })]),
    ], d({ gap: 11 }, undefined, { gap: 7 })),
  ]),
};
