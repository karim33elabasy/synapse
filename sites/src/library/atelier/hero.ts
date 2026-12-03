// Atelier · hero_editorial (art-direction § 4.2.1): 7/5 split — eyebrow rule, a Naskh display H1 with one accent word,
// lead, the CTA pair and a hairline proof row from the clinic's own numbers at the start; an arched photo (or the arch
// plate) with a floating «next free slot» card over its corner at the end. Phone: picture first (5:4), then the text.
import type { Design } from "../types.ts";
import { atDoctor, col, cls, ctas, d, el, eyebrow, h, lead, photo, proof, row, sec, T, orIf } from "../dsl.ts";
import { vh, vphoto } from "../clinical/_vert.ts";

export const hero: Design = {
  key: "atelier_hero_editorial",
  theme: "atelier",
  category: "hero",
  pattern: "hero_editorial",
  name: T("هيرو تحريري بصورة مقوّسة", "Editorial hero with an arched photo"),
  tags: ["هيرو", "تحريري", "قوس", "راقي", "hero", "editorial", "arch", "premium"],
  vertical: null,
  section: sec({ anchor: "top" }, d({ pad: "airy" }, undefined, { pt: 5, pb: 9 }), [
    row("7-5", [
      col([
        eyebrow("{clinic} · {branch}", "{clinic} · {branch}"),
        vh("h1", ["رعاية {accent:متصمّمة} | على مقاسك، بهدوء.", "Care {accent:designed} | around you, calmly."], {
          dental: ["ابتسامة {accent:متصمّمة} | على مقاسك، بهدوء.", "A smile {accent:designed} | around you, calmly."],
          derma: ["بشرة {accent:مرتاحة} | على مقاسك، بهدوء.", "Skin {accent:at ease} | around you, calmly."],
        }),
        orIf(lead("احجز كشف، واعرف الخطة والتكلفة قبل ما نبدأ — من غير ما تلتزم بحاجة.",
          "Book a check-up and know the plan and cost before we start — with no commitment."), "promise:written_plan", ["خطة مكتوبة وسعر واضح قبل ما نبدأ، ومتابعة من أول كشف لآخر جلسة — من غير أي مفاجآت.", "A written plan and a clear price before we start, and care from the first visit to the last — no surprises."]),
        ctas("احجز كشف", "Book a check-up"),
        proof(["doctors", "services", "branches"]),
      ], d({ valign: "end", gap: 6 }, undefined, { gap: 4 }, { anim: "fade-up" })),
      col([
        // The arch leads with the clinic's own doctor when one has a portrait (S5 / A2), else the starter photo.
        vphoto(atDoctor(photo("E0xu1n9yiPk", { ar: "4:5", mask: "arch", phoneAr: "3:2", cls: ["hero-scale"] })), { dental: "QA9fRIi6sFw", derma: "tsf9tVO8-Nw" }),
        el("callout", { label: T("أقرب ميعاد متاح", "Next free slot"), value: T("احجز في دقيقة", "Book in a minute"), sub: T("{branch}", "{branch}"), dot: true }, cls(["overlap-corner"])),
      ]),
    ], d({ gap: 11, valign: "end" }, undefined, { gap: 7 })), // phone: the H1 first, then the arch (A1)
  ]),
};
