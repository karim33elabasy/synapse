// Noir · before / after slider (art-direction § 4.8 slider): a 4/8 split — a sticky intro (caps label, two-weight H2,
// the honest line, «ابعت صورتك» on WhatsApp and a monochrome detail photo) beside the clinic's consented pairs as drag
// sliders. With no pairs yet the intro and the photo read as a complete invitation.
import type { Design } from "../types.ts";
import { col, d, el, eyebrow, h, p, row, sec, T } from "../dsl.ts";
import { pic } from "./kit.ts";

export const trustSlider: Design = {
  key: "noir_trust_slider",
  theme: "noir",
  category: "trust",
  pattern: "slider",
  name: T("قبل وبعد بالسحب", "Before and after slider"),
  tags: ["قبل وبعد", "نتائج", "سلايدر", "before after", "results", "slider"],
  vertical: null,
  section: sec({ anchor: "results", menu: T("قبل وبعد", "Before / after") }, d({ pad: "normal" }), [
    row("4-8", [
      col([
        eyebrow("قبل وبعد", "Before / after"),
        h("h2", "اسحب | **وشوف {accent:الفرق}.**", "Drag | **and see the {accent:difference}.**"),
        p("حالات حقيقية بموافقة أصحابها. كل حالة ليها ظروفها، والنتيجة بتختلف من شخص للتاني.", "Real cases, shared with consent. Every case is different and results vary."),
        el("button", { label: T("ابعت صورة ابتسامتك", "Send a photo of your smile"), link: "@whatsapp", variant: "outline", size: "md", fallback: true }),
        pic("p5z1v8RWEpM", { ar: "4:5", mask: "round", treat: "mono", plate: "grain", phoneAr: "16:9", cls: ["grain"] }),
      ], { ...d({ gap: 5 }), cls: ["sticky-intro"] }),
      col([el("before_after", { variant: "slider", pairs: [] })]),
    ], d({ gap: 11 }, undefined, { gap: 7 })),
  ]),
};
