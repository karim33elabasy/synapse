// Clinical · before / after (art-direction § 4.8): honest results — at the start how the photos are taken (same angle,
// same light, written consent, results differ), at the end the clinic's own pairs as a keyboard-accessible slider.
// Fix round: without the clinic's own pairs the whole section collapses on publish (core), the editor shows a hint.
import type { Design } from "../types.ts";
import { T, check, col, ctas, d, el, ex, eyebrow, h, hint, p, row, sec } from "../dsl.ts";

export const beforeAfter: Design = {
  key: "clinical_trust_before_after",
  theme: "clinical",
  category: "trust",
  pattern: "slider",
  name: T("قبل وبعد بموافقة المريض", "Before / after with consent"),
  tags: ["قبل وبعد", "نتايج", "حالات", "before", "after", "results", "cases"],
  vertical: null,
  section: sec({ anchor: "results", menu: T("قبل وبعد", "Results") }, d({ pad: "normal", rule: "top" }), [
    row("5-7", [
      col([
        eyebrow("حالات من العيادة", "Cases from the clinic"),
        h("h2", "نتايج {accent:حقيقية}، بموافقة أصحابها.", "{accent:Real} results, shared with consent."),
        p("كل صورة هنا لمريض وافق كتابيًا إنها تتنشر. النتيجة بتختلف من حالة للتانية، والدكتور بيقولك المتوقع في الكشف.",
          "Every photo here is of a patient who agreed in writing. Results differ from case to case; the doctor tells you what to expect at the visit."),
        ex(check([["نفس الزاوية ونفس الإضاءة", "Same angle, same light"], ["من غير فلاتر ولا تعديل", "No filters, no edits"], ["موافقة مكتوبة لكل صورة", "Written consent for every photo"]])),
        ctas("احجز كشف", "Book a check-up"),
      ], d({ gap: 5 })),
      col([
        el("before_after", { variant: "slider", pairs: [] }),
        hint("ضع صور حالاتك هنا (قبل وبعد، بموافقة مكتوبة). من غير صور القسم ده مش بيظهر في الموقع.", "Put your own before/after pairs here (with written consent). Without them this section is not published."),
      ], d({ valign: "center", gap: 4 })),
    ], d({ gap: 11 }, undefined, { gap: 7 })),
  ]),
};
