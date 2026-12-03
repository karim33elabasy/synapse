// Noir · hero_cinematic (art-direction § 4.2.3; fix round: a portrait that reads — no X-ray — and copy per vertical,
// neutral by default): a full-bleed monochrome cover (photo, else the grain plate) with a
// directional gradient from the text side and film grain; a thin / bold two-weight H1 with one champagne word, the
// CTA pair, and the clinic's numbers in Instrument Serif on hairlines. Phone: the cover fades into the page.
import type { Design } from "../types.ts";
import { atDoctor, col, ctas, d, eyebrow, ifSells, photo, row, sec, statBand, T } from "../dsl.ts";
import { byV, vh, vp, vphoto } from "../clinical/_vert.ts";

export const hero: Design = {
  key: "noir_hero_cinematic",
  theme: "noir",
  category: "hero",
  pattern: "hero_cinematic",
  name: T("هيرو سينمائي بصورة كاملة", "Cinematic full-bleed hero"),
  tags: ["هيرو", "فخم", "سينمائي", "hero", "luxury", "cinematic"],
  vertical: null,
  section: sec({ anchor: "top", width: "wide", cover: true }, d({ pad: "airy", minvh: 92 }, undefined, { minvh: 0, pt: 12, pb: 8 }), [
    row("1", [col([vphoto(atDoctor(photo("7Fi8JF1ci8k", { treat: "cinematic", mask: "none", plate: "grain", cls: ["grain", "hero-scale"] })), { dental: "DDi6R1DGnoQ" })])]),
    row("1", [col([
      // Fix round 4 (CRITIQUE4 P0-2): «ابتسامة هوليوود» only for a clinic that sells veneers; every other dental clinic
      // gets the neutral smile line.
      ifSells(byV(eyebrow("{clinic} · {branch}", "{clinic} · {branch}"), { derma: { text: T("جلدية وتجميل", "Skin and aesthetics") } }), "veneers", ["ابتسامة هوليوود · {branch}", "Hollywood smile · {branch}"]),
      ifSells(vh("h1", ["رعاية هادية، | **بتفاصيل {accent:دقيقة}.**", "Quiet care, | **in {accent:precise} detail.**"], {
        dental: ["ابتسامة على مقاسك، | **بلمسة {accent:طبيعية}.**", "A smile made for you, | **with a {accent:natural} touch.**"],
        derma: ["بشرتك، | **بنتيجة {accent:طبيعية}.**", "Your skin, | **with a {accent:natural} result.**"],
      }), "veneers", ["ابتسامة هوليوود | **بلمسة {accent:طبيعية}.**", "A Hollywood smile | **with a {accent:natural} touch.**"]),
      vp(["استشارة بالحجز، وتعرف الخطة والسعر قبل أي خطوة.", "A consultation by appointment; the plan and price before any step."], {
        dental: ["استشارة تعرف فيها شكل الخطة والتكلفة قبل ما نلمس سنة واحدة.", "A consultation: the plan and the cost before we touch a single tooth."],
        derma: ["كشف للبشرة، وخطة جلسات توافق عليها قبل ما نبدأ.", "A skin assessment and a session plan you approve before we begin."],
      }, d({ fs: "lg", maxw: 620 })),
      byV(ctas("احجز استشارة", "Book a consultation", ["اسأل على واتساب", "Ask on WhatsApp"]), { dental: { items: (ctas("احجز استشارة", "Book a consultation", ["ابعت صورة ابتسامتك", "Send a photo of your smile"]).props as { items: unknown }).items } }),
    ], d({ gap: 6, maxw: 1120 }, undefined, undefined, { anim: "fade-up" }))], d({ pt: 11 }, undefined, { pt: 0 })),
    row("1", [col([statBand(["doctors", "services", "specialties", "branches"])])], d({ mt: 10 }, undefined, { mt: 7 })),
  ]),
};
