// Atelier · hero_statement (art-direction § 4.2.6): no picture at all — one Naskh sentence at display size across
// eight columns, then a 7/5 row: the lead and the CTA pair at the start, the hairline proof row resting on the end.
// For clinics without photos yet and for a calm second home page. Phone: the sentence, the lead, the buttons, the proof.
import type { Design } from "../types.ts";
import { col, ctas, d, eyebrow, h, lead, proof, row, sec, T } from "../dsl.ts";

export const heroStatement: Design = {
  key: "atelier_hero_statement",
  theme: "atelier",
  category: "hero",
  pattern: "hero_statement",
  name: T("هيرو بجملة واحدة كبيرة", "One-sentence statement hero"),
  tags: ["هيرو", "جملة", "بدون صور", "هادي", "hero", "statement", "no photo", "typographic"],
  vertical: null,
  section: sec({ anchor: "intro" }, d({ pad: "airy" }, undefined, { pt: 7, pb: 9 }), [
    row("8-4", [
      col([
        eyebrow("{clinic} · {branch}", "{clinic} · {branch}"),
        h("h1", "تجميل هادي، | نتيجته {accent:تشبهك} إنت.", "Quiet aesthetics, | results that {accent:look like} you."),
      ], d({ gap: 6 }, undefined, { gap: 4 }, { anim: "fade-up" })),
      col([]),
    ]),
    row("7-5", [
      col([
        lead("بنبدأ بكشف وصور، وبعدها خطة مكتوبة فيها كل خطوة وتكلفتها. مفيش حاجة بتحصل قبل ما توافق عليها.",
          "We start with an exam and photos, then a written plan with every step and its cost. Nothing happens before you agree."),
        ctas("احجز استشارة", "Book a consultation"),
      ], d({ gap: 6 }, undefined, { gap: 5 })),
      col([proof(["doctors", "services", "branches"])], d({ valign: "end" })),
    ], d({ gap: 11, valign: "end", mt: 9 }, undefined, { gap: 7, mt: 6 })),
  ]),
};
