// Bold · offer card (art-direction § 4.6) for the instalments headline the Egyptian ads run («خصم … والباقي تقسيط بدون
// فوايد»): 5/7 — the promise and what the price includes as a ruled list at the start, the offer card at the end
// under the implant photo (a photo inside the card overlaps the oversized price on desktop; see NEEDS.md). Prices are EXAMPLES the clinic replaces.
import type { Design } from "../types.ts";
import { T, col, d, el, ex, eyebrow, h, needs, row, sec, orIf } from "../dsl.ts";
import { EXAMPLE_NOTE, fine, photo } from "./_kit.ts";

export const offerSingle: Design = {
  key: "bold_offer_instalments",
  theme: "bold",
  category: "offer",
  pattern: "card",
  name: T("عرض واحد بسعر مكتوب", "One offer, a written price"),
  tags: ["عرض", "زراعة", "سعر", "offer", "implant", "price"],
  vertical: "dental",
  section: sec({ anchor: "offer", menu: T("العرض", "Offer") }, d({ pad: "normal", rule: "top" }), [
    row("5-7", [
      col([
        eyebrow("إيه اللي في العرض", "What the offer includes"),
        orIf(h("h2", "عرض واحد، {accent:واضح} قبل ما تبدأ.", "One offer, {accent:clear} before you start."), "offer_price", ["سعر واحد، {accent:تعرفه} قبل ما تبدأ.", "One price, {accent:known} before you start."]),
        ex(el("list", { icon: "check", items: [
          { text: T("كشف وأشعة بانوراما", "Check-up and a panoramic X-ray") },
          { text: T("الزرعة والدعامة والتاج", "The implant, abutment and crown") },
          { text: T("متابعة بعد التركيب", "Follow-up after fitting") },
          { text: T("خطة وسعر مكتوبين قبل ما تبدأ", "A written plan and price before you start") },
        ] }, { cls: ["hairline-list"] })),
        fine("السعر النهائي بيتحدد بعد الكشف والأشعة.", "The final price is set after the check-up and X-ray."),
        needs(fine("ممكن تقسّط الباقي، حسب موافقة شركة التمويل.", "The rest can be paid in instalments, subject to the finance company's approval."), "instalments"),
      ], d({ gap: 5 })),
      ex(col([photo("q1KLbswF70Y", { ar: "16:9" }), el("offer", {
        title: T("زراعة سن كاملة", "A complete dental implant"),
        price: 16000, old_price: 20000,
        until: "2027-01-31", note: EXAMPLE_NOTE,
      })], d({ gap: 4, valign: "start" }))),
    ], d({ gap: 9 }, undefined, { gap: 7 })),
  ]),
};
