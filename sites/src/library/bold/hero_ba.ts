// Bold · hero_ba: before / after first (Bold's own § 2 rule) — the H1 promises evidence, not results (Meta health-ad
// policy: no guaranteed-result claims in the headline). A statement row with the CTA pair at the end, then one case as
// two big labelled art plates side by side even on phone, then the consent line. The clinic replaces the plates with its
// own consented photos; a stock before / after would be deceptive.
import type { Design } from "../types.ts";
import { col, ctas, d, eyebrow, h, lead, proof, row, sec, T } from "../dsl.ts";
import { BA_CONSENT, baRows } from "./_kit.ts";

export const heroBa: Design = {
  key: "bold_hero_ba",
  theme: "bold",
  category: "hero",
  pattern: "hero_before_after",
  name: T("هيرو قبل وبعد", "Before / after hero"),
  tags: ["هيرو", "قبل وبعد", "حالات", "نتايج", "hero", "before after", "cases"],
  vertical: null,
  section: sec({ anchor: "top" }, d({ pad: "normal" }, undefined, { pt: 5 }), [
    row("8-4", [
      col([
        eyebrow("حالات من العيادة", "Cases from the clinic"),
        h("h1", "شوف حالاتنا {accent:قبل} ما تقرر.", "See our cases {accent:before} you decide."),
        lead("صور حقيقية من {clinic} بموافقة أصحابها، نفس الزاوية والإضاءة. اسأل الطبيب يناسبك إيه.", "Real photos from {clinic}, with consent, same angle and light. Ask the doctor what suits you."),
      ], d({ gap: 5 })),
      col([ctas("احجز كشف", "Book a check-up"), proof(["doctors", "branches"])], d({ valign: "end", gap: 6 })),
    ], d({ valign: "end", gap: 9 }, undefined, { gap: 6 })),
    ...baRows([["مكان حالتك: تبييض بالليزر · جلسة واحدة", "Your case here: laser whitening · one session"]], "4:3", "4:5"),
    row("1", [col([BA_CONSENT()])]),
  ]),
};
