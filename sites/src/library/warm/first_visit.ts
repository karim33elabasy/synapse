// Warm · «what to expect on your first visit» (fix round): a photo of a care moment (people, by vertical; the clinic's
// own replaces it) in a soft rounded frame at the start; at the end the four steps of the first visit with durations
// and what to bring. Neutral steps; the paediatric wording is its vertical variant.
import type { Design } from "../types.ts";
import { col, ctas, d, eyebrow, row, sec, stepsOf, T } from "../dsl.ts";
import { vh, vp, vphoto } from "../clinical/_vert.ts";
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
      col([vphoto(pic("ibZ2QiKkEsg", { ar: "4:3", mask: "round", phoneAr: "3:2", plate: "rings" }), {
        pediatrics: "kinSYGfBSzc", dental: "Bg81yWKZlMg", physio: "uLWW09LLG04", derma: "Skzxaqy8KpQ",
      })]),
      col([
        eyebrow("أول زيارة", "Your first visit"),
        vh("h2", ["هتعرف إيه اللي | {accent:هيحصل}.", "Know what will | {accent:happen}."]),
        stepsOf([
          ["الاستقبال: ملف صغير بالبيانات والتاريخ المرضي (5 دقايق)", "Reception: a short file with your details and history (5 minutes)"],
          ["التعارف: الدكتور بيسمع منك الأول، من غير استعجال (10 دقايق)", "Getting to know you: the doctor listens first, without rushing (10 minutes)"],
          ["الكشف: فحص كامل، وكل خطوة بتتقال قبلها (15 دقيقة)", "The check-up: a full exam, each step said before it happens (15 minutes)"],
          ["الخطة: العلاج أو المتابعة مكتوبين، وميعاد الزيارة الجاية", "The plan: treatment or follow-up in writing, and the next visit"],
        ]),
        vp(["هاتوا معاكم: أي تحاليل أو أشعة قديمة، وأسماء الأدوية اللي بتاخدوها.", "Bring any previous tests or scans, and the names of the medicines you take."], {
          pediatrics: ["هاتوا معاكم: كارنيه التطعيمات، أي تحاليل قديمة، ولعبة الطفل المفضلة لو تحبوا.", "Bring the vaccine card, any previous tests, and your child's favourite toy if you like."],
        }, d({ fs: "sm" })),
        ctas("احجز أول زيارة", "Book a first visit"),
      ], d({ gap: 5, valign: "center" })),
    ], d({ gap: 11, valign: "center" }, undefined, { gap: 7 })),
  ]),
};
