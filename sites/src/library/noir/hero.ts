// Noir · hero_cinematic (art-direction § 4.2.3): a full-bleed monochrome cover (photo, else the grain plate) with a
// directional gradient from the text side and film grain; a thin / bold two-weight H1 with one champagne word, the
// CTA pair, and the clinic's numbers in Instrument Serif on hairlines. Phone: the cover fades into the page.
import type { Design } from "../types.ts";
import { col, ctas, d, eyebrow, h, lead, photo, row, sec, statBand, T } from "../dsl.ts";

export const hero: Design = {
  key: "noir_hero_cinematic",
  theme: "noir",
  category: "hero",
  pattern: "hero_cinematic",
  name: T("هيرو سينمائي بصورة كاملة", "Cinematic full-bleed hero"),
  tags: ["هيرو", "فخم", "سينمائي", "hero", "luxury", "cinematic"],
  vertical: null,
  section: sec({ anchor: "top", width: "wide", cover: true }, d({ pad: "airy", minvh: 92 }, undefined, { minvh: 0, pt: 12, pb: 8 }), [
    row("1", [col([photo("QWgq6Rjw0SE", { treat: "cinematic", mask: "none", plate: "grain", cls: ["grain", "hero-scale"] })])]),
    row("1", [col([
      eyebrow("تصميم ابتسامة رقمي", "Digital smile design"),
      h("h1", "ابتسامة هوليوود | **بلمسة {accent:طبيعية}.**", "A Hollywood smile | **with a {accent:natural} touch.**"),
      lead("بنصمّم ابتسامتك على الكمبيوتر وتشوفها قبل ما نلمس سنة واحدة.", "We design your smile on screen so you see it before we touch a single tooth."),
      ctas("احجز استشارة", "Book a consultation", ["ابعت صورة ابتسامتك", "Send a photo of your smile"]),
    ], d({ gap: 6, maxw: 1120 }, undefined, undefined, { anim: "fade-up" }))], d({ pt: 11 }, undefined, { pt: 0 })),
    row("1", [col([statBand(["doctors", "services", "specialties", "branches"])])], d({ mt: 10 }, undefined, { mt: 7 })),
  ]),
};
