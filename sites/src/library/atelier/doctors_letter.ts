// Atelier · a letter from the doctor (art-direction § 4.4 spotlight): a quiet stacked head, then the first doctor large
// (photo or mono plate), a few words in their own voice set in Naskh, name and role, the credentials the clinic enters
// as a ruled two-column list, and one button. The words are a starting text the doctor rewrites.
import type { Design } from "../types.ts";
import { col, d, el, eyebrow, h, row, sec, T } from "../dsl.ts";

export const doctorsLetter: Design = {
  key: "atelier_doctors_letter",
  theme: "atelier",
  category: "doctors",
  pattern: "spotlight",
  name: T("كلمة من الطبيب", "A letter from the doctor"),
  tags: ["طبيب", "مؤسس", "كلمة", "اقتباس", "doctor", "founder", "letter", "quote", "spotlight"],
  vertical: null,
  section: sec({ anchor: "founder", menu: T("الدكتور", "The doctor") }, d({ pad: "normal", rule: "top" }), [
    row("1", [col([
      eyebrow("كلمة من الدكتور", "From the doctor"),
      h("h2", "أفضل نتيجة | هي اللي {accent:محدش} يلاحظها.", "The best result | is the one {accent:nobody} notices."),
    ], d({ gap: 4, maxw: 760 }))]),
    row("1", [col([el("doctors", {
      variant: "spotlight", button: true,
      quote: T("بحب أشرح الخطة كاملة قبل ما نبدأ: إيه اللي هنعمله، ليه، وهيتكلف كام. لما تبقى فاهم كل خطوة، بتبقى مرتاح في كل جلسة.",
        "I like to explain the whole plan before we start: what we will do, why, and what it costs. When you understand every step, every session feels easier."),
    })])]),
  ]),
};
