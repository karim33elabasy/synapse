// Atelier · the process as a numbered ledger (landing recipe B «Process steps»): a sticky intro (head and one line) at
// the start, four numbered hairline steps at the end — each with what happens and how long. Lines, no boxes or icons.
import type { Design } from "../types.ts";
import { col, d, el, eyebrow, h, p, row, sec, T } from "../dsl.ts";
import { pic } from "./kit.ts";

const step = (ar: string, en: string) => ({ text: T(ar, en) });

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
        pic("BiFMiJR1o2E", { ar: "4:5", mask: "arch", plate: "arch" }),
      ], { ...d({ gap: 6 }), cls: ["sticky-intro"] }),
      col([el("list", { ordered: true, items: [
        step("الكشف والاستشارة — حوالي نص ساعة: بنسمعك، بنصوّر، وبنشرحلك الاختيارات.", "Exam and consultation — about thirty minutes: we listen, take photos and explain the options."),
        step("الخطة المكتوبة — الخطوات وعدد الجلسات والتكلفة، تاخدها معاك وتفكر براحتك.", "The written plan — steps, sessions and cost, to take home and think over."),
        step("الجلسات — بمواعيد ثابتة مع نفس الدكتور، وكل جلسة بتعرف هيحصل فيها إيه.", "The sessions — at fixed times with the same doctor; you know what each one involves."),
        step("المتابعة — زيارة بعد أسبوعين ورسالة على واتساب نطمن فيها عليك.", "Follow-up — a visit two weeks later and a WhatsApp message to check on you."),
      ] }, { cls: ["hairline-list"], desktop: { fs: "lg" } })]),
    ], d({ gap: 11 }, undefined, { gap: 6 })),
  ]),
};
