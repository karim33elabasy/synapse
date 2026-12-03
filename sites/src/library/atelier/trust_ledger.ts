// Atelier · stats and trust as a ledger (art-direction § 4.9 / § 4.11): at the start a stacked head and the clinic's
// own numbers (doctors, services, branches — from its data, never invented); at the end the way the clinic works as a
// ruled list (sterilisation, written plan, agreed price, records, follow-up) and the insurers it enters, inline.
import type { Design } from "../types.ts";
import { col, d, el, eyebrow, h, p, proof, row, sec, T } from "../dsl.ts";
import { pic } from "./kit.ts";

export const trustLedger: Design = {
  key: "atelier_trust_ledger",
  theme: "atelier",
  category: "stats",
  pattern: "proof",
  name: T("ليه تطمن: أرقام وطريقة شغل", "Why trust us: numbers and how we work"),
  tags: ["ثقة", "أرقام", "تعقيم", "تأمين", "شهادات", "trust", "stats", "insurance", "sterilisation"],
  vertical: null,
  section: sec({ anchor: "trust", menu: T("ليه إحنا", "Why us") }, d({ pad: "normal", rule: "top" }), [
    row("5-7", [
      col([
        eyebrow("ليه تطمن", "Why trust us"),
        h("h2", "قبل ما تيجي، | {accent:اعرف} بنشتغل إزاي.", "Before you come, | {accent:know} how we work."),
        p("ده اللي بنعمله مع كل مريض، من غير استثناء — ولو عندك سؤال عن أي نقطة اسألنا قبل الحجز.", "This is what we do with every patient, without exception — ask about any point before you book."),
        proof(["doctors", "services", "branches"]),
        pic("ZSZClcM0qWQ", { ar: "3:2", plate: "stripe" }),
      ], { ...d({ gap: 6 }), cls: ["sticky-intro"] }),
      col([
        el("list", { icon: "seal-check", items: [
          { text: T("الأدوات بتتعقّم بعد كل مريض، والمستهلكات بتتفتح قدامك.", "Instruments are sterilised after every patient; disposables are opened in front of you.") },
          { text: T("خطة علاج مكتوبة فيها الخطوات والتكلفة، تاخدها معاك وتفكر براحتك.", "A written plan with steps and costs that you take home to think over.") },
          { text: T("السعر اللي اتفقنا عليه هو اللي هتدفعه؛ أي تغيير بنقولك عليه الأول.", "The price we agree is the price you pay; any change is discussed first.") },
          { text: T("أشعتك وصورك محفوظة في ملفك، وتقدر تطلبها في أي وقت.", "Your X-rays and photos stay in your file; ask for them any time.") },
          { text: T("متابعة بعد كل جلسة برسالة، ولو حصل أي حاجة بنشوفك بسرعة.", "A follow-up message after each session, and a quick visit if anything comes up.") },
        ] }, { cls: ["hairline-list"] }),
        el("insurance", { variant: "inline", items: [] }),
      ], d({ gap: 6 })),
    ], d({ gap: 11 }, undefined, { gap: 7 })),
  ]),
};
