// Atelier · stats and trust as a ledger (art-direction § 4.9 / § 4.11): at the start a stacked head and the clinic's
// own numbers (doctors, services, branches — from its data, never invented); at the end the way the clinic works as a
// ruled list (sterilisation, written plan, agreed price, records, follow-up) and the insurers it enters, inline.
import type { Design } from "../types.ts";
import { col, d, el, eyebrow, h, orIf, p, promised, promiseHead, proof, row, sec, T } from "../dsl.ts";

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
        promiseHead("h2", ["قبل ما تيجي، | {accent:اعرف} العيادة.", "Before you come, | {accent:know} the clinic."], ["قبل ما تيجي، | {accent:اعرف} بنشتغل إزاي.", "Before you come, | {accent:know} how we work."]),
        orIf(p("لو عندك سؤال عن أي حاجة، اسألنا قبل الحجز.", "If you have a question about anything, ask us before you book."), "promises:3",
          ["ده اللي بنعمله، ولو عندك سؤال عن أي نقطة اسألنا قبل الحجز.", "This is how we work — ask about any point before you book."]),
        proof(["doctors", "services", "branches"]),
      ], { ...d({ gap: 5 }), cls: ["sticky-intro"] }),
      col([
        promised(["sterile", "written_plan", "agreed_price", "records", "followup_whatsapp"], { cls: ["hairline-list"] }),
        el("insurance", { variant: "inline", items: [] }),
      ], d({ gap: 6 })),
    ], d({ gap: 11 }, undefined, { gap: 7 })),
  ]),
};
