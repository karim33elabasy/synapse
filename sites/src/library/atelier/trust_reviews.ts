// Atelier · testimonials as one large quote (art-direction § 4.7 `quote_large`): a stacked head, then one patient's
// words set in Naskh at quote size (only items the clinic marked as consented are shown), and a quiet line sending
// people to the clinic's Google reviews on the map. With no reviews yet, the head and the Google line stand alone.
import type { Design } from "../types.ts";
import { col, d, el, eyebrow, h, p, row, sec, T } from "../dsl.ts";

export const trustReviews: Design = {
  key: "atelier_trust_reviews",
  theme: "atelier",
  category: "trust",
  pattern: "quote_large",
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
        el("testimonials", { variant: "quote_large", items: [] }),
        p("بننشر الكلام بموافقة صاحبه، وباسمه الأول بس. وتقدر تقرا كل تقييماتنا على جوجل.", "We publish words only with the person's consent, with a first name only. All our reviews are on Google.", d({ fs: "sm", color: "muted" })),
        el("button", { label: T("اقرا التقييمات على خرائط جوجل", "Read our reviews on Google Maps"), link: "@map", variant: "link", size: "md", fallback: false }),
      ], d({ gap: 5 })),
    ], d({ gap: 11 }, undefined, { gap: 6 })),
  ]),
};
