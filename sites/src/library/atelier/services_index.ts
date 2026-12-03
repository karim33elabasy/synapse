// Atelier · services as a price index by speciality (art-direction § 4.3 `tabs`): on the sunken paper, a split header,
// then the whole list grouped by speciality behind quiet tabs (all rows readable without JS), ruled rows with «يبدأ من»
// prices, and one small honest note under it. No picture — the prices are the content.
import type { Design } from "../types.ts";
import { T, col, d, el, needs, p, row, sec, splitHead } from "../dsl.ts";

export const servicesIndex: Design = {
  key: "atelier_services_index",
  theme: "atelier",
  category: "services",
  pattern: "tabs",
  name: T("قائمة أسعار حسب التخصص", "Price index by speciality"),
  tags: ["خدمات", "أسعار", "تبويبات", "تخصصات", "services", "prices", "tabs", "price list"],
  vertical: null,
  section: sec({ anchor: "prices", menu: T("الأسعار", "Prices") }, d({ pad: "normal", rule: "top" }), [
    splitHead(["قائمة الأسعار", "Price list"], ["الخدمات {accent:وأسعارها}، | قبل ما تحجز.", "Treatments {accent:and prices}, | before you book."],
      ["الأسعار دي بداية كل خدمة. السعر النهائي بيتحدد بعد الكشف.", "These are starting prices. The final price is set after the check-up."]),
    row("1", [col([el("services", { variant: "tabs", installments: T("تقسيط متاح", "Instalments") })])]),
    row("1", [col([needs(p("التقسيط متاح — اسألنا عن الطريقة اللي تناسبك.", "Instalments available — ask us which option suits you.", d({ fs: "sm", color: "muted" })), "instalments")])], d({ mt: 0 })),
  ]),
};
