// Clinical · offer card (art-direction § 4.6): a check-up package — what it includes, the price as typography with the
// old price struck, the instalments line, WhatsApp «احجز العرض» + book; an equipment photo at the end (the grid plate
// with the price numeral without one). The prices are EXAMPLES the clinic replaces (the note says they are confirmed).
import type { Design } from "../types.ts";
import { col, d, el, row, sec, splitHead, T } from "../dsl.ts";
import { altOf, stockOf } from "./_pics.ts";

export const offer: Design = {
  key: "clinical_offer_checkup",
  theme: "clinical",
  category: "offer",
  pattern: "card",
  name: T("عرض باقة كشف بالتقسيط", "Check-up package with instalments"),
  tags: ["عرض", "باقة", "سعر", "تقسيط", "خصم", "offer", "package", "price", "instalments"],
  vertical: null,
  section: sec({ anchor: "offer", menu: T("العروض", "Offers"), surface: "sunken" }, d({ pad: "normal" }), [
    splitHead(["عرض الشهر", "This month"], ["باقة كشف شامل {accent:بسعر واحد}.", "A full check-up {accent:at one price}."],
      ["كل اللي محتاجه علشان تطمن على نفسك في زيارة واحدة، والنتايج بتتشرحلك في نفس الأسبوع.", "Everything you need for peace of mind in one visit; results explained within the week."]),
    row("1", [col([el("offer", {
      title: T("كشف باطنة + تحاليل أساسية", "Internal medicine visit + core lab tests"),
      body: T("كشف عند استشاري باطنة، صورة دم كاملة، سكر تراكمي، وظائف كلى وكبد، ومتابعة النتايج مع الدكتور.",
        "A visit with an internal medicine consultant, full blood count, HbA1c, kidney and liver function, and a results review with the doctor."),
      price: 850, old_price: 1200,
      installments: T("أو قسّط أي علاج بعده على 6 شهور", "Or spread any treatment after it over 6 months"),
      note: T("الأسعار أمثلة وبتتأكد عند الحجز · لأول زيارة", "Prices are examples, confirmed when you book · first visit"),
      stock: stockOf("EKPk2Z9G6CU"), alt: altOf("EKPk2Z9G6CU"), plate: "grid",
    })])], d({ mt: 9 }, undefined, { mt: 6 })),
  ]),
};
