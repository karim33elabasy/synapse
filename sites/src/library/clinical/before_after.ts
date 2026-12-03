// Clinical · before / after (art-direction § 4.8): honest results — at the start how the photos are taken (same angle,
// same light, written consent, results differ), at the end the clinic's own pairs as a keyboard-accessible slider.
// Without pairs the start column still reads as a complete section (the widget shows nothing invented).
import type { Design } from "../types.ts";
import { check, cls, col, ctas, d, el, eyebrow, h, p, row, sec, T } from "../dsl.ts";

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
        check([["نفس الزاوية ونفس الإضاءة", "Same angle, same light"], ["من غير فلاتر ولا تعديل", "No filters, no edits"], ["موافقة مكتوبة لكل صورة", "Written consent for every photo"]]),
        ctas("احجز كشف", "Book a check-up"),
      ], d({ gap: 5 })),
      col([
        el("before_after", { variant: "slider", pairs: [] }),
        h("h3", "إزاي بنعرض الحالات", "How cases are shown"),
        el("list", { icon: "seal-check", items: [
          { text: T("كل حالة معاها نوع العلاج وعدد الجلسات", "Every case shows the treatment and the number of sessions") },
          { text: T("الحالات من شغل العيادة نفسها وبتتحدّث كل شهر", "Cases are the clinic's own work, updated monthly") },
          { text: T("تقدر تطلب تشوف حالات شبه حالتك في الكشف", "Ask to see cases like yours at your visit") },
        ] }, cls(["hairline-list"])),
      ], d({ valign: "center", gap: 4 })),
    ], d({ gap: 11 }, undefined, { gap: 7 })),
  ]),
};
