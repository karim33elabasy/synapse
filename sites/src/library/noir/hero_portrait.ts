// Noir · a portrait-format hero (art-direction § 4.2, split variant): a tall 4:5 monochrome detail photograph with grain
// at the start (instrument on black; the grain plate without a photo), and at the end the caps label, a thin / bold H1,
// the lead, the CTA pair and the proof row on hairlines. Phone: the picture shortens to 4:3 above the text.
import type { Design } from "../types.ts";
import { col, ctas, d, eyebrow, h, lead, proof, row, sec, T } from "../dsl.ts";
import { pic } from "./kit.ts";

export const heroPortrait: Design = {
  key: "noir_hero_portrait",
  theme: "noir",
  category: "hero",
  pattern: "hero_editorial",
  name: T("هيرو بصورة طولية أبيض وأسود", "Hero with a tall monochrome photo"),
  tags: ["هيرو", "فخم", "أبيض وأسود", "صورة طولية", "hero", "luxury", "monochrome", "portrait"],
  vertical: null,
  section: sec({ anchor: "intro" }, d({ pad: "airy" }, undefined, { pt: 11, pb: 9 }), [
    row("5-7", [
      col([pic("ySYocl8xMj4", { ar: "4:5", mask: "round", treat: "mono", plate: "grain", phoneAr: "4:3", cls: ["grain", "hero-scale"] })]),
      col([
        eyebrow("تجميل الأسنان · {branch}", "Aesthetic dentistry · {branch}"),
        h("h1", "تفاصيل صغيرة، | **فرق {accent:كبير}.**", "Small details, | **a {accent:big} difference.**"),
        lead("كل ابتسامة بتتصمم على مقاس الوش والشفايف، وبتشوفها على الشاشة قبل أي خطوة.",
          "Every smile is designed for the face and lips, and you see it on screen before any step."),
        ctas("احجز استشارة", "Book a consultation", ["كلّمنا واتساب", "WhatsApp us"]),
        proof(["doctors", "services", "branches"]),
      ], d({ gap: 6, valign: "center" }, undefined, { gap: 5 }, { anim: "fade-up" })),
    ], d({ gap: 11 }, undefined, { gap: 7 })),
  ]),
};
