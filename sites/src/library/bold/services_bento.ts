// Bold · services bento (art-direction § 4.3): a statement header with the CTA at the end, then the clinic's own
// treatments as a bento — one feature tile (the treatment the ads push, with instalment chips) and small tiles with
// heavy names and «يبدأ من» prices. Real data only.
import type { Design } from "../types.ts";
import { btn, col, d, el, row, sec, splitHead, T } from "../dsl.ts";

export const servicesBento: Design = {
  key: "bold_services_bento",
  theme: "bold",
  category: "services",
  pattern: "bento",
  name: T("الخدمات في مربعات بالسعر", "Services bento with prices"),
  tags: ["خدمات", "أسعار", "تقسيط", "services", "prices", "bento"],
  vertical: null,
  section: sec({ anchor: "services", menu: T("الخدمات", "Services") }, d({ pad: "normal" }), [
    splitHead(["الخدمات", "Treatments"], ["اختار، {accent:واعرف السعر}.", "Choose, {accent:see the price}."], undefined,
      btn("كل الأسعار على واتساب", "All prices on WhatsApp", "@whatsapp", "outline", "md")),
    row("1", [col([el("services", { variant: "bento", limit: 5, installments: T("تقسيط بدون فوايد · valU · InstaPay", "No-interest instalments · valU · InstaPay") })])]),
  ]),
};
