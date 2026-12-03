// Atelier · before / after as a journal (art-direction § 4.8 pairs): a split head (title at the start; the honest
// line and «ابعت صورتك» at the end), then the clinic's consented pairs side by side with قبل / بعد labels and a caption.
// With no pairs yet the head is a complete invitation on its own (send a photo on WhatsApp for an opinion).
import type { Design } from "../types.ts";
import { col, d, el, row, sec, splitHead, T } from "../dsl.ts";

export const trustResults: Design = {
  key: "atelier_trust_results",
  theme: "atelier",
  category: "trust",
  pattern: "pairs",
  name: T("قبل وبعد بصور متجاورة", "Before and after pairs"),
  tags: ["قبل وبعد", "نتائج", "صور", "حالات", "before after", "results", "cases"],
  vertical: null,
  section: sec({ anchor: "results", menu: T("قبل وبعد", "Before / after") }, d({ pad: "normal" }), [
    splitHead(["حالات من العيادة", "From the clinic"], ["نتايج {accent:حقيقية}، | بموافقة أصحابها.", "{accent:Real} results, | shared with consent."],
      ["كل حالة ليها ظروفها، والنتيجة بتختلف من شخص للتاني. ابعتلنا صورة ابتسامتك ونقولك رأينا بصراحة.", "Every case is different and results vary. Send us a photo of your smile for an honest opinion."],
      { label: T("ابعت صورتك على واتساب", "Send your photo on WhatsApp"), link: "@whatsapp", variant: "outline", size: "md", fallback: true }),
    row("1", [col([el("before_after", { variant: "pairs", pairs: [] })])]),
  ]),
};
