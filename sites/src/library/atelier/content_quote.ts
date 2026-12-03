// Atelier · an editorial interlude (art-direction § 2.9 «one photo or statement band per page»): a 5/7 split — a tall
// arched photograph of an arched hallway at the start (the arch plate without it), and at the end one large Naskh
// statement of how the clinic works, a short paragraph and a quiet signature line. Breaks the list rhythm of a page.
import type { Design } from "../types.ts";
import { col, d, eyebrow, h, own, p, row, sec, T } from "../dsl.ts";
import { pic } from "./kit.ts";

export const contentQuote: Design = {
  key: "atelier_content_quote",
  theme: "atelier",
  category: "content",
  pattern: "statement",
  name: T("فاصل تحريري بصورة قوس", "Editorial interlude with an arch"),
  tags: ["فاصل", "فلسفة", "صورة", "عن العيادة", "interlude", "statement", "photo", "about"],
  vertical: null,
  section: sec({ anchor: "approach" }, d({ pad: "airy" }), [
    row("5-7", [
      // Fix round 3 (CRITIQUE3 P1-15): the clinic's own photo only (a stock hallway read as «our clinic»); the arch plate without it.
      col([own(pic("uaD-0u_DwQw", { ar: "4:5", mask: "arch", plate: "arch", phoneAr: "4:3" }))]),
      col([
        eyebrow("طريقتنا", "Our approach"),
        h("h2", "مش بنبيعلك جلسات. | بنقولك {accent:محتاج} إيه، | وإيه اللي مش محتاجه.", "We don't sell sessions. | We tell you what you {accent:need}, | and what you don't."),
        p("أحيانًا أحسن نصيحة إنك متعملش حاجة دلوقتي — ومن حقك تسأل، وتاخد وقتك علشان تقرر براحتك.",
          "Sometimes the right advice is to do nothing yet — ask anything, and take your time to decide."),
        p("— الفريق الطبي في {clinic}", "— The medical team at {clinic}", d({ fs: "sm", color: "muted" })),
      ], d({ gap: 6, valign: "center" })),
    ], d({ gap: 11 }, undefined, { gap: 7 })),
  ]),
};
