// Noir · hero_offer (art-direction § 4.2.5, landing recipe A): the Hollywood-smile offer above the fold. Start: caps
// label, the thin / bold two-weight H1 with one champagne word, WhatsApp first, the clinic's numbers on hairlines; end:
// the offer card — example price in Instrument Serif against the usual one, the sticker, the instalments line.
// Prices are EXAMPLES the clinic replaces (the card's note says so).
import type { Design } from "../types.ts";
import { col, d, el, h, lead, payments, proof, row, sec, T } from "../dsl.ts";
import { waFirst } from "./kit.ts";

export const heroOffer: Design = {
  key: "noir_hero_offer",
  theme: "noir",
  category: "hero",
  pattern: "hero_offer",
  name: T("هيرو عرض ابتسامة هوليوود", "Hollywood smile offer hero"),
  tags: ["هيرو", "عرض", "هوليوود", "فينير", "تقسيط", "إعلان", "hero", "offer", "hollywood smile", "veneers", "instalments", "landing"],
  vertical: "dental",
  section: sec({ anchor: "special" }, d({ pad: "airy" }, undefined, { pt: 11, pb: 9 }), [
    row("1", [col([
      el("eyebrow", { tag: T("عرض الشهر", "This month"), text: T("فينير إيماكس + تصميم ابتسامة رقمي", "E.max veneers + digital smile design") }),
      h("h1", "ابتسامة هوليوود | **بالتقسيط {accent:المريح}.**", "A Hollywood smile | **in easy {accent:instalments}.**"),
    ], d({ gap: 5 }, undefined, undefined, { anim: "fade-up" }))]),
    row("7-5", [
      col([
        lead("جلسة تصميم رقمي تشوف فيها شكل ابتسامتك قبل ما نبدأ، وبعدها الخطة والتكلفة مكتوبين.",
          "A digital design session shows your smile before we start; then the plan and the cost, in writing."),
        waFirst("ابعت صورة ابتسامتك", "Send a photo of your smile", ["احجز استشارة", "Book a consultation"]),
        proof(["doctors", "services", "branches"]),
      ], d({ gap: 6, valign: "end" }, undefined, { gap: 5 })),
      col([el("offer", {
        title: T("فينير إيماكس — 10 أسنان", "E.max veneers — 10 teeth"),
        body: T("تصميم ابتسامة رقمي، تجربة مؤقتة قبل التركيب، وزيارة متابعة.", "Digital smile design, a temporary try-in before fitting, and a follow-up visit."),
        price: 32000, old_price: 40000, sticker: T("-20%", "-20%"),
        installments: T("أو 2,700 ج.م شهريًا على 12 شهر", "or EGP 2,700 a month over 12 months"),
        note: T("الأسعار هنا مثال؛ السعر النهائي بيتحدد بعد الكشف.", "Prices shown are an example; the final price is set after the exam."),
      }), payments()], d({ valign: "center", gap: 5 })),
    ], d({ gap: 11, mt: 8 }, undefined, { gap: 7, mt: 6 })),
  ]),
};
