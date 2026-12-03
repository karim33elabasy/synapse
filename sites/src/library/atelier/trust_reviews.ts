// Atelier · testimonials as one large quote (art-direction § 4.7 `quote_large`): a stacked head, then one patient's
// words set in Naskh at quote size (only items the clinic marked as consented are shown), and the widget's one link to
// the clinic's reviews (from the owner's rating link).
import type { Design } from "../types.ts";
import { col, d, el, eyebrow, h, p, row, sec, T } from "../dsl.ts";

export const trustReviews: Design = {
  key: "atelier_trust_reviews",
  theme: "atelier",
  category: "trust",
  pattern: "single",
  name: T("رأي مريض باقتباس كبير", "One large patient quote"),
  tags: ["آراء", "تقييمات", "اقتباس", "ثقة", "reviews", "testimonials", "quote", "trust"],
  vertical: null,
  section: sec({ anchor: "reviews", menu: T("آراء", "Reviews") }, d({ pad: "normal", rule: "top" }), [
    row("4-8", [
      col([
        eyebrow("آراء المرضى", "Patients"),
        h("h2", "اسأل اللي {accent:جرّب} قبلك.", "Ask someone who {accent:came} before you."),
      ], d({ gap: 4 })),
      col([
        el("testimonials", { variant: "single", items: [] }),
        // Fix round 3 (CRITIQUE3 P2-20): one Google link — the widget's own (from the owner's rating link), not a second button.
        p("بننشر الكلام بموافقة صاحبه، وباسمه الأول بس.", "We publish words only with the person's consent, with a first name only.", d({ fs: "sm", color: "muted" })),
      ], d({ gap: 5 })),
    ], d({ gap: 11 }, undefined, { gap: 6 })),
  ]),
};
