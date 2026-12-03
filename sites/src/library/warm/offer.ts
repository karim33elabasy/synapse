// Warm · offer card: a first-year follow-up package for babies — what it includes, the price in the numeral face with
// the old price struck, a per-quarter instalments line, WhatsApp first; a soft photo of a child's hand and wooden
// blocks (no face) at the end, the rings plate without it. Prices are EXAMPLES, said so on the card.
import type { Design } from "../types.ts";
import { col, d, el, row, sec, stackHead, T } from "../dsl.ts";
import { altOf, stockOf } from "./_pics.ts";

export const offer: Design = {
  key: "warm_offer_followup",
  theme: "warm",
  category: "offer",
  pattern: "card",
  name: T("باقة متابعة بالتقسيط", "Follow-up package with instalments"),
  tags: ["عرض", "باقة", "متابعة", "أطفال", "تقسيط", "offer", "package", "follow-up", "instalments"],
  vertical: null,
  section: sec({ anchor: "offer", menu: T("الباقات", "Packages") }, d({ pad: "normal" }), [
    stackHead(["باقة السنة الأولى", "First-year package"], ["متابعة السنة الأولى {accent:في باقة} واحدة.", "The first year of check-ups {accent:in one} package."],
      ["كشوفات النمو في مواعيدها، والدكتور متاح لأسئلتك بين الزيارات.", "Growth check-ups on schedule, and the doctor there for your questions in between."]),
    row("1", [col([el("offer", {
      title: T("6 كشوفات متابعة للرضيع", "6 baby follow-up visits"),
      body: T("قياس الوزن والطول ومحيط الراس، متابعة التطعيمات، ونصايح الرضاعة والأكل في كل زيارة.",
        "Weight, length and head circumference, the vaccine schedule, and feeding advice at every visit."),
      price: 2400, old_price: 3000,
      installments: T("أو 600 جنيه كل 3 شهور", "Or EGP 600 every 3 months"),
      note: T("الأسعار أمثلة وبتتأكد عند الحجز · التطعيمات بتتحسب لوحدها", "Prices are examples, confirmed when you book · vaccines are extra"),
      stock: stockOf("V2UzEUfMo2M"), alt: altOf("V2UzEUfMo2M"), plate: "rings",
    })])], d({ mt: 8 }, undefined, { mt: 6 })),
  ]),
};
