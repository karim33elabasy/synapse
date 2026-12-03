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
          ["الاستقبال: الاسم والسن وأي تاريخ مرضي", "Reception: name, age and any medical history"],
          ["التعارف: احكوا للدكتور إيه اللي مضايقكم", "Getting to know you: tell the doctor what's wrong"],
          ["الكشف: فحص، واسألوا عن أي خطوة قبلها", "The check-up: an exam; ask about any step before it"],
          ["الخطة: العلاج، ولو محتاجين ميعاد تاني بتحجزوه", "The plan: the treatment, and the next visit if you need one"],
        ]),
        vp(["هاتوا معاكم: أي تحاليل أو أشعة قديمة، وأسماء الأدوية اللي بتاخدوها.", "Bring any previous tests or scans, and the names of the medicines you take."], {
          pediatrics: ["هاتوا معاكم: كارنيه التطعيمات، أي تحاليل قديمة، ولعبة الطفل المفضلة لو تحبوا.", "Bring the vaccine card, any previous tests, and your child's favourite toy if you like."],
        }, d({ fs: "sm" })),
        ctas("احجز أول زيارة", "Book a first visit"),
      ], d({ gap: 5, valign: "center" })),
    ], d({ gap: 11, valign: "center" }, undefined, { gap: 7 })),
  ]),
};
