// Noir · doctor spotlight (art-direction § 4.4): a large 4:5 portrait (the clinic's photo, else the mono plate) beside
// the doctor's name, bio and credentials from the clinic's data (fix round: a 4/8 split so one doctor fills the row;
// no invented quote).
import type { Design } from "../types.ts";
import { col, d, el, eyebrow, orIf, p, row, sec, T } from "../dsl.ts";
import { vh } from "../clinical/_vert.ts";

export const doctors: Design = {
  key: "noir_doctors_spotlight",
  theme: "noir",
  category: "doctors",
  pattern: "spotlight",
  name: T("الطبيب في الضوء", "Doctor spotlight"),
  tags: ["طبيب", "مؤسس", "doctor", "founder", "spotlight"],
  vertical: null,
  section: sec({ anchor: "doctor", menu: T("الطبيب", "The doctor") }, d({ pad: "normal" }), [
    row("4-8", [
      col([eyebrow("الطبيب", "The doctor"), vh("h2", ["اللي {accent:هيتابع} معاك.", "Who {accent:looks after} you."], { dental: ["اللي {accent:هيصمّم} ابتسامتك.", "Who {accent:designs} your smile."], derma: ["اللي {accent:هيتابع} بشرتك.", "Who {accent:looks after} your skin."] }),
        orIf(p("اعرف مين هيكشف عليك قبل ما تحجز، واسأله عن أي حاجة قبل ما تبدأ.", "Know who will see you before you book, and ask anything before you start."),
          "promise:same_doctor", ["الطبيب اللي بيكشف هو اللي بيعالج ويتابع، من الاستشارة لآخر زيارة.", "The doctor who examines you treats and follows you, from the consultation to the last visit."])], d({ gap: 5 }, undefined, { gap: 4 }, { cls: ["sticky-intro"] })),
      col([el("doctors", { variant: "spotlight", button: true })]),
    ], d({ gap: 10 }, { stack: true, gap: 7 }, { gap: 6 })),
  ]),
};
