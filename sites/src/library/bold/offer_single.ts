// Bold · offer card (art-direction § 4.6) for the instalments headline the Egyptian ads run («خصم … والباقي تقسيط بدون
// فوايد»): 5/7 — the promise and what the price includes as a ruled list at the start, the offer card at the end
// under the implant photo (a photo inside the card overlaps the oversized price on desktop; see NEEDS.md). Prices are EXAMPLES the clinic replaces.
import type { Design } from "../types.ts";
import { col, d, el, eyebrow, h, row, sec, T } from "../dsl.ts";
import { EXAMPLE_NOTE, fine, photo } from "./_kit.ts";

export const offerSingle: Design = {
  key: "bold_offer_instalments",
  theme: "bold",
  category: "offer",
  pattern: "card",
  name: T("عرض واحد بالتقسيط", "One offer with instalments"),
  tags: ["عرض", "تقسيط", "زراعة", "سعر", "valU", "offer", "instalments", "implant", "price"],
  vertical: "dental",
  section: sec({ anchor: "offer", menu: T("العرض", "Offer") }, d({ pad: "normal", rule: "top" }), [
    row("5-7", [
      col([
        eyebrow("إيه اللي في العرض", "What the offer includes"),
        h("h2", "ادفع جزء، {accent:والباقي تقسيط}.", "Pay part now, {accent:the rest in instalments}."),
        el("list", { icon: "check", items: [
          { text: T("كشف وأشعة بانوراما", "Check-up and a panoramic X-ray") },
          { text: T("الزرعة والدعامة والتاج", "The implant, abutment and crown") },
          { text: T("متابعة بعد التركيب", "Follow-up after fitting") },
          { text: T("خطة وسعر مكتوبين قبل ما تبدأ", "A written plan and price before you start") },
        ] }, { cls: ["hairline-list"] }),
        fine("التقسيط حسب موافقة شركة التمويل. السعر النهائي بيتحدد بعد الكشف والأشعة.", "Instalments subject to the finance company's approval. The final price is set after the check-up and X-ray."),
      ], d({ gap: 5 })),
      col([photo("q1KLbswF70Y", { ar: "16:9" }), el("offer", {
        title: T("زراعة سن كاملة", "A complete dental implant"),
        price: 16000, old_price: 20000,
        installments: T("مقدم 4,000 ج.م والباقي على 12 شهر بدون فوايد", "4,000 EGP down, the rest over 12 months, no interest"),
        until: "2027-01-31", note: EXAMPLE_NOTE,
      })], d({ gap: 4, valign: "start" })),
    ], d({ gap: 9 }, undefined, { gap: 7 })),
  ]),
};
