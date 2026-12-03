// Warm · doctor spotlight: the lead doctor large on the sunken cream — portrait (mono plate without it), a few warm
// words in the rounded display face, how they work as a ruled list, the book button.
import type { Design } from "../types.ts";
import { col, d, el, row, sec, stackHead, T } from "../dsl.ts";

export const doctorsSpotlight: Design = {
  key: "warm_doctors_spotlight",
  theme: "warm",
  category: "doctors",
  pattern: "spotlight",
  name: T("الدكتور في الصدارة بكلمة منه", "Doctor spotlight with their words"),
  tags: ["طبيب", "دكتور", "أطفال", "عائلي", "doctor", "spotlight", "family"],
  vertical: null,
  section: sec({ anchor: "doctor", menu: T("الدكتور", "The doctor"), surface: "sunken" }, d({ pad: "normal" }), [
    stackHead(["هتقابل مين", "Who you will meet"], ["دكتور {accent:بيسمع} قبل ما يكتب.", "A doctor who {accent:listens} before writing."]),
    row("1", [col([el("doctors", {
      variant: "spotlight",
      quote: T("أهم حاجة إن الطفل يخرج من الكشف مش خايف يرجع، والأهل يخرجوا فاهمين كل كلمة اتقالت.",
        "What matters most is that the child leaves unafraid to come back, and the parents leave understanding every word."),
      creds: [
        { text: T("عضو نقابة أطباء مصر", "Member of the Egyptian Medical Syndicate") },
        { text: T("وقت كافي لكل كشف", "Enough time for every visit") },
        { text: T("شرح مكتوب للعلاج والجرعات", "Treatment and doses explained in writing") },
        { text: T("رد على أسئلتك على واتساب", "Answers your questions on WhatsApp") },
      ],
      button: true,
    })])], d({ mt: 8 }, undefined, { mt: 6 })),
  ]),
};
