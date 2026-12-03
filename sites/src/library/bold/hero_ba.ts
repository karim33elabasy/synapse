// Bold · hero_ba: before / after first (Bold's own § 2 rule) — the H1 promises evidence, not results (Meta health-ad
// policy: no guaranteed-result claims in the headline; it holds even before the clinic adds a case). A statement row with the CTA pair at the end, then one case as
// two big labelled art plates side by side even on phone, then the consent line. The clinic replaces the plates with its
// own consented photos; a stock before / after would be deceptive.
import type { Design } from "../types.ts";
import { col, ctas, d, eyebrow, h, lead, proof, row, sec, T, orIf } from "../dsl.ts";
import { BA_CONSENT, baRows } from "./_kit.ts";
import type { Item } from "../dsl.ts";

const req = (x: Item): Item => ({ ...x, props: { ...(x.props ?? {}), requires: "cases" } });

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
        // B1: the H1 and lead hold with or without cases; the line that says the clinic has them waits for its own
        // consented pairs (`requires: "cases"`, met by the before / after widget below).
        req(eyebrow("حالات من العيادة", "Cases from the clinic")),
        h("h1", "اعرف هتوصل لإيه {accent:قبل} ما تقرر.", "Know what to expect {accent:before} you decide."),
        orIf(lead("كشف في {clinic}، واسأل الطبيب يناسبك إيه قبل أي خطوة.", "A check-up at {clinic}; ask the doctor what suits you before any step."), "promise:written_plan", ["كشف وخطة مكتوبة وسعر واضح في {clinic}، واسأل الطبيب يناسبك إيه قبل أي خطوة.", "A check-up, a written plan and a clear price at {clinic} — ask the doctor what suits you before any step."]),
      ], d({ gap: 5 })),
      col([ctas("احجز كشف", "Book a check-up"), proof(["doctors", "branches"])], d({ valign: "end", gap: 6 })),
    ], d({ valign: "end", gap: 9 }, undefined, { gap: 6 })),
    ...baRows([["مكان حالتك: تبييض بالليزر · جلسة واحدة", "Your case here: laser whitening · one session"]], "4:3", "4:5"),
    row("1", [col([req(BA_CONSENT())])]),
  ]),
};
