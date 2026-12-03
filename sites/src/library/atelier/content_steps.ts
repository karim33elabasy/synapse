// Atelier · the process as a numbered ledger (landing recipe B «Process steps»): a sticky intro (head and one line) at
// the start, four steps at the end in the core `steps` timeline — a bold title, a muted line, the duration where it is known.
// Lines, no boxes or icons.
import type { Design } from "../types.ts";
import { col, d, el, eyebrow, h, p, row, sec, T } from "../dsl.ts";

const step = (title: [string, string], text: [string, string], time?: [string, string]) =>
  ({ title: T(title[0], title[1]), text: T(text[0], text[1]), ...(time ? { time: T(time[0], time[1]) } : {}) });

export const contentSteps: Design = {
  key: "atelier_content_steps",
  theme: "atelier",
  category: "content",
  pattern: "steps",
  name: T("خطوات العلاج بالترتيب", "The treatment, step by step"),
  tags: ["خطوات", "رحلة العلاج", "إزاي", "steps", "process", "how it works"],
  vertical: null,
  section: sec({ anchor: "steps", menu: T("إزاي بنشتغل", "How it works") }, d({ pad: "normal", rule: "top" }), [
    row("4-8", [
      col([
        eyebrow("إزاي بنشتغل", "How it works"),
        h("h2", "من أول رسالة | لحد {accent:النتيجة}.", "From the first message | to the {accent:result}."),
        p("كل خطوة بتعرفها قبلها، ومفيش خطوة بتتعمل من غير موافقتك.", "You know every step before it happens, and none happens without your agreement."),
      ], { ...d({ gap: 5 }), cls: ["sticky-intro"] }),
      col([el("steps", { layout: "vertical", items: [
        step(["الكشف والاستشارة", "Exam and consultation"], ["بنسمعك، بنصوّر، وبنشرحلك الاختيارات.", "We hear what you want, take photos and go through the options."]),
        step(["الخطة", "The plan"], ["الخطوات وعدد الجلسات والتكلفة، وتفكر براحتك قبل ما تقرر.", "Steps, sessions and cost, and time to think before you decide."]),
        step(["الجلسات", "The sessions"], ["بمواعيد بتحجزها، وقبل أي جلسة بتعرف هيحصل فيها إيه.", "At times you book; before a session you know what it involves."]),
        step(["المتابعة", "Follow-up"], ["لو الخطة فيها زيارة تانية، بتحجز ميعادها قبل ما تمشي.", "If the plan includes another visit, you book it before you leave."]),
      ] })]),
    ], d({ gap: 11 }, undefined, { gap: 6 })),
  ]),
};
