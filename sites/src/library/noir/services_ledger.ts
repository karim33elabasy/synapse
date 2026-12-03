// Noir · treatments as a price ledger (art-direction § 4.3 list_ruled, dark): a sticky 4-column intro (caps label,
// two-weight H2, one line and a 4:5 monochrome photo of the instruments tray) beside the clinic's treatments as ruled
// rows — serif number, name, one line, «يبدأ من» price in Instrument Serif, arrow circle — with the instalments tag.
import type { Design } from "../types.ts";
import { col, d, el, eyebrow, h, p, row, sec, T } from "../dsl.ts";
import { pic } from "./kit.ts";

export const servicesLedger: Design = {
  key: "noir_services_ledger",
  theme: "noir",
  category: "services",
  pattern: "list_ruled",
  name: T("العلاجات في قائمة أسعار", "Treatments as a price ledger"),
  tags: ["علاجات", "أسعار", "قائمة", "تقسيط", "treatments", "prices", "ledger", "list"],
  vertical: null,
  section: sec({ anchor: "prices", menu: T("الأسعار", "Prices") }, d({ pad: "normal" }), [
    row("4-8", [
      col([
        eyebrow("الأسعار", "Prices"),
        h("h2", "السعر | **قبل {accent:الكرسي}.**", "The price | **before the {accent:chair}.**"),
        p("أسعار البداية معلنة لكل علاج، والنهائي بتعرفه مكتوب بعد الكشف. التقسيط متاح على أغلب العلاجات.",
          "Starting prices for every treatment; the final one in writing after the exam. Instalments on most treatments."),
        pic("0H-wN7m9y0k", { ar: "4:5", mask: "round", treat: "mono", plate: "grain", phoneAr: "16:9", cls: ["grain"] }),
      ], { ...d({ gap: 5 }), cls: ["sticky-intro"] }),
      col([el("services", { variant: "list_ruled", limit: 8, installments: T("تقسيط", "Instalments") })]),
    ], d({ gap: 11 }, undefined, { gap: 7 })),
  ]),
};
