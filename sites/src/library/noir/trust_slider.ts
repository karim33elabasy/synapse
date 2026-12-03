// Noir · before / after slider (art-direction § 4.8 slider): a split head (caps label, two-weight H2, the honest line
// and «ابعت صورة ابتسامتك» on WhatsApp), then the clinic's consented pairs as drag sliders across the full width — wide
// enough to drag at 1024 and on tablet. With no pairs yet the head reads as a complete invitation.
import type { Design } from "../types.ts";
import { col, d, el, row, sec, splitHead, T } from "../dsl.ts";

export const trustSlider: Design = {
  key: "noir_trust_slider",
  theme: "noir",
  category: "trust",
  pattern: "slider",
  name: T("قبل وبعد بالسحب", "Before and after slider"),
  tags: ["قبل وبعد", "نتائج", "سلايدر", "before after", "results", "slider"],
  vertical: null,
  section: sec({ anchor: "results", menu: T("قبل وبعد", "Before / after") }, d({ pad: "normal" }), [
    splitHead(["قبل وبعد", "Before / after"], ["اسحب | **وشوف {accent:الفرق}.**", "Drag | **and see the {accent:difference}.**"],
      ["حالات حقيقية بموافقة أصحابها. كل حالة ليها ظروفها، والنتيجة بتختلف من شخص للتاني.", "Real cases, shared with consent. Every case is different and results vary."],
      { label: T("ابعت صورة ابتسامتك", "Send a photo of your smile"), link: "@whatsapp", variant: "outline", size: "md", fallback: true }),
    row("1", [col([el("before_after", { variant: "slider", pairs: [] })])]),
  ]),
};
