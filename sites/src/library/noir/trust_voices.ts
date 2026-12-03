// Noir · patients' words in three columns (art-direction § 4.7 `cards`): a split head, then up to three short quotes
// on hairline tops with a first name — only items the clinic marked as consented are shown — and the Google line.
// With no reviews yet the head and the Google link stand alone as an invitation.
import type { Design } from "../types.ts";
import { col, d, el, row, sec, splitHead, T, needs } from "../dsl.ts";

export const trustVoices: Design = {
  key: "noir_trust_voices",
  theme: "noir",
  category: "trust",
  pattern: "cards",
  name: T("آراء المرضى في تلات أعمدة", "Patients' words in three columns"),
  tags: ["آراء", "تقييمات", "ثقة", "reviews", "testimonials", "trust"],
  vertical: null,
  // Fix round 3: only with the clinic's own consented quotes (never a «their words» heading over no words).
  section: needs(sec({ anchor: "reviews", menu: T("آراء", "Reviews"), surface: "sunken" }, d({ pad: "normal" }), [
    splitHead(["آراء المرضى", "Patients"], ["بكلامهم، | **مش {accent:بكلامنا}.**", "In their words, | **not {accent:ours}.**"],
      ["بننشر الكلام بموافقة صاحبه وباسمه الأول بس. كل تقييماتنا موجودة على جوجل.", "Published with consent, first names only. All our reviews are on Google."],
      { label: T("التقييمات على خرائط جوجل", "Our reviews on Google Maps"), link: "@map", variant: "outline", size: "md", fallback: false }),
    row("1", [col([el("testimonials", { variant: "cards", items: [] })])]),
  ]), "reviews"),
};
