// Warm · «what to expect on your first visit»: a soft photo of wooden blocks (rings plate without it) at the start;
// at the end the four steps of the first visit as a numbered ruled list with durations, and what to bring.
import type { Design } from "../types.ts";
import { cls, col, ctas, d, el, eyebrow, h, p, row, sec, T } from "../dsl.ts";
import { pic } from "./_pics.ts";

export const firstVisit: Design = {
  key: "warm_content_first_visit",
  theme: "warm",
  category: "content",
  pattern: "steps",
  name: T("أول زيارة خطوة بخطوة", "Your first visit, step by step"),
  tags: ["أول زيارة", "خطوات", "إزاي", "first visit", "steps", "process"],
  vertical: null,
  section: sec({ anchor: "first-visit", menu: T("أول زيارة", "First visit") }, d({ pad: "normal" }), [
    row("5-7", [
      col([pic("3lyDYaYj3pQ", { ar: "4:5", mask: "blob", phoneAr: "3:2", plate: "rings" })]),
      col([
        eyebrow("أول زيارة", "Your first visit"),
        h("h2", "هتعرف إيه اللي {accent:هيحصل}.", "Know what will {accent:happen}."),
        el("list", { ordered: true, items: [
          { text: T("الاستقبال: ملف صغير بالبيانات والتاريخ المرضي (5 دقايق)", "Reception: a short file with details and history (5 minutes)") },
          { text: T("التعارف: الدكتور بيسمع منك ويتعرف على الطفل بهدوء (10 دقايق)", "Getting to know you: the doctor listens and meets your child calmly (10 minutes)") },
          { text: T("الكشف: فحص كامل وقياس النمو، وكل خطوة بتتقال قبلها (15 دقيقة)", "The check-up: a full exam and growth measures, each step said first (15 minutes)") },
          { text: T("الخطة: العلاج أو المتابعة مكتوبين، وميعاد الزيارة الجاية", "The plan: treatment or follow-up in writing, and the next visit") },
        ] }, cls(["hairline-list"])),
        p("هاتوا معاكم: كارنيه التطعيمات، أي تحاليل قديمة، ولعبة الطفل المفضلة لو تحبوا.",
          "Bring: the vaccine card, any previous tests, and your child's favourite toy if you like.", d({ fs: "sm" })),
        ctas("احجز أول زيارة", "Book a first visit"),
      ], d({ gap: 5, valign: "center" })),
    ], d({ gap: 11, valign: "center" }, undefined, { gap: 7 })),
  ]),
};
