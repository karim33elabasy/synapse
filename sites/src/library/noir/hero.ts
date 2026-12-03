// Noir · hero_cinematic (art-direction § 4.2.3; fix round: a portrait that reads — no X-ray — and copy per vertical,
// neutral by default): a full-bleed monochrome cover (photo, else the grain plate) with a
// directional gradient from the text side and film grain; a thin / bold two-weight H1 with one champagne word, the
// CTA pair, and the clinic's numbers in Instrument Serif on hairlines. Phone: the cover fades into the page.
import type { Design } from "../types.ts";
import { atDoctor, col, ctas, d, eyebrow, h, lead, photo, row, sec, statBand, T } from "../dsl.ts";
import { byV, vh, vp, vphoto, vt } from "../clinical/_vert.ts";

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
      byV(eyebrow("{clinic} · {branch}", "{clinic} · {branch}"), { dental: { text: T("تصميم ابتسامة رقمي", "Digital smile design") }, derma: { text: T("جلدية وتجميل", "Skin and aesthetics") } }),
      vh("h1", ["رعاية هادية، | **بتفاصيل {accent:دقيقة}.**", "Quiet care, | **in {accent:precise} detail.**"], {
        dental: ["ابتسامة هوليوود | **بلمسة {accent:طبيعية}.**", "A Hollywood smile | **with a {accent:natural} touch.**"],
        derma: ["بشرتك، | **بنتيجة {accent:طبيعية}.**", "Your skin, | **with a {accent:natural} result.**"],
      }),
      vp(["استشارة بالحجز، خطة مكتوبة، وسعر واضح قبل أي خطوة.", "A consultation by appointment, a written plan and a clear price before any step."], {
        dental: ["بنصمّم ابتسامتك على الكمبيوتر وتشوفها قبل ما نلمس سنة واحدة.", "We design your smile on screen so you see it before we touch a single tooth."],
        derma: ["كشف بشرة دقيق، وخطة جلسات مكتوبة تشوفها وتوافق عليها قبل ما نبدأ.", "A careful skin assessment and a written session plan you see and approve before we begin."],
      }, d({ fs: "lg", maxw: 620 })),
      byV(ctas("احجز استشارة", "Book a consultation", ["اسأل على واتساب", "Ask on WhatsApp"]), { dental: { items: (ctas("احجز استشارة", "Book a consultation", ["ابعت صورة ابتسامتك", "Send a photo of your smile"]).props as { items: unknown }).items } }),
    ], d({ gap: 6, maxw: 1120 }, undefined, undefined, { anim: "fade-up" }))], d({ pt: 11 }, undefined, { pt: 0 })),
    row("1", [col([statBand(["doctors", "services", "specialties", "branches"])])], d({ mt: 10 }, undefined, { mt: 7 })),
  ]),
};
