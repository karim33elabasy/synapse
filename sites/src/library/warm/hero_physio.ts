// Warm · physiotherapy hero (hero_statement + picture): one statement across the page, then a split — the equipment
// wall photo (rings plate without it) at the start, the lead, the conditions as a ruled list and the CTA pair at the
// end. Grown-up and calm; no stock patient. Phone: statement, picture, text.
import type { Design } from "../types.ts";
import { cls, col, ctas, d, el, eyebrow, h, ifSells, lead, row, sec, T } from "../dsl.ts";
import { pic } from "./_pics.ts";

export const heroPhysio: Design = {
  key: "warm_hero_physio",
  theme: "warm",
  category: "hero",
  pattern: "hero_statement",
  name: T("هيرو العلاج الطبيعي", "Physiotherapy hero"),
  tags: ["هيرو", "علاج طبيعي", "ظهر", "رقبة", "ركبة", "hero", "physiotherapy", "back", "knee"],
  vertical: "physio",
  section: sec({ anchor: "move" }, d({ pad: "normal" }, undefined, { pt: 5 }), [
    row("1", [col([
      ifSells(eyebrow("{clinic} · {branch}", "{clinic} · {branch}"), "physio", ["علاج طبيعي وتأهيل · {branch}", "Physiotherapy · {branch}"]),
      h("h1", "رجّع حركتك | {accent:خطوة} بخطوة.", "Get moving again, | {accent:step} by step.", d({ maxw: 900 })),
    ], d({ gap: 4 }, undefined, undefined, { anim: "fade-up" }))]),
    row("7-5", [
      col([pic("pbUWW-CBoqY", { ar: "3:2", mask: "round", phoneAr: "4:3", plate: "rings" })]),
      col([
        lead("جلسة تقييم أولى، وبعدها برنامج تمارين بعدد الجلسات والمدة، بيتعدل مع تحسّنك.",
          "A first assessment, then an exercise programme with the number of sessions and duration, adjusted as you improve."),
        el("list", { icon: "check-circle", items: [
          { text: T("آلام الظهر والرقبة", "Back and neck pain") }, { text: T("خشونة وإصابات الركبة", "Knee wear and injuries") },
          { text: T("التأهيل بعد العمليات والكسور", "Rehab after surgery and fractures") }, { text: T("إصابات الملاعب", "Sports injuries") },
        ] }, cls(["hairline-list", "cols-2"])),
        ctas("احجز جلسة تقييم", "Book an assessment"),
      ], d({ gap: 6, valign: "center" }, undefined, { gap: 5 })),
    ], d({ gap: 10, mt: 9, valign: "center" }, undefined, { gap: 6, mt: 6 })),
  ]),
};
