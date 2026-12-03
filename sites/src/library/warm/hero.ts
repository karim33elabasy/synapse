// Warm · hero_family (art-direction § 2 warm + § 4.2.1 adapted): text at the start with a hand-drawn underline under
// the accent word, a square photo in a soft blob frame (or the rings plate) at the end, a proof row; friendly
// without cartoons. Phone: picture first.
import type { Design } from "../types.ts";
import { cls, col, ctas, d, el, eyebrow, h, lead, photo, proof, row, sec, T } from "../dsl.ts";

export const hero: Design = {
  key: "warm_hero_family",
  theme: "warm",
  category: "hero",
  pattern: "hero_editorial",
  name: T("هيرو عائلي بصورة ناعمة", "Family hero with a soft photo"),
  tags: ["هيرو", "عائلي", "أطفال", "hero", "family", "kids", "soft"],
  vertical: null,
  section: sec({ anchor: "top" }, d({ pad: "airy" }, undefined, { pt: 5, pb: 9 }), [
    row("7-5", [
      col([
        eyebrow("{clinic}", "{clinic}"),
        h("h1", "رعاية {accent:دافية} | لكل العيلة.", "{accent:Warm} care | for the whole family."),
        lead("مواعيد مظبوطة، شرح هادي لكل خطوة، ومكان مريح للصغير قبل الكبير.", "On-time visits, a calm explanation of every step and a comfortable place for little ones and grown-ups."),
        ctas("احجز زيارة", "Book a visit"),
        proof(["doctors", "services", "branches"]),
      ], d({ valign: "center", gap: 6 }, undefined, { gap: 4 }, { anim: "fade-up" })),
      col([
        photo("2d3cHa8RMSY", { ar: "1:1", mask: "blob", phoneAr: "3:2" }),
        el("callout", { label: T("زيارتك الأولى", "Your first visit"), value: T("كشف هادي من غير استعجال", "A calm, unhurried check-up"), dot: true }, cls(["overlap-corner"])),
      ]),
    ], d({ gap: 10, valign: "center" }, undefined, { reverse: true, gap: 7 })),
  ]),
};
