// Bold · testimonials with numbers (art-direction § 4.7 + § 4.9): 5/7 — the clinic's real numbers (doctors, services,
// branches from its own data) under a heavy H2 at the start, the patients' words at the end (google_strip: the big
// Google rating once the clinic types it, short quotes with first names). Quotes ship as UNCONSENTED placeholders: the
// published page shows none until the clinic writes real ones and ticks consent — never invented reviews.
import type { Design } from "../types.ts";
import { col, d, el, eyebrow, h, row, sec, statBand, T } from "../dsl.ts";

const q = (ar: string, en: string, name: string) => ({ text: T(ar, en), name, consented: false });

export const trustReviews: Design = {
  key: "bold_trust_reviews_numbers",
  theme: "bold",
  category: "trust",
  pattern: "google_strip",
  name: T("آراء المرضى بالأرقام", "Reviews with numbers"),
  tags: ["آراء", "تقييمات", "جوجل", "أرقام", "reviews", "testimonials", "google", "numbers"],
  vertical: null,
  section: sec({ anchor: "reviews", menu: T("آراء", "Reviews") }, d({ pad: "normal", rule: "top" }), [
    row("5-7", [
      col([
        eyebrow("آراء المرضى", "Patients' words"),
        h("h2", "اسمع من {accent:اللي جرّبوا}.", "Hear it from {accent:those who came}."),
        statBand(["doctors", "services", "branches"]),
      ], d({ gap: 6 })),
      col([el("testimonials", {
        variant: "google_strip",
        items: [
          q("اكتب هنا رأي مريض حقيقي زي ما قاله — جملة أو اتنين.", "A real patient's words, as they said them — a sentence or two.", "الاسم الأول"),
          q("رأي تاني: إيه اللي عجبه في الكشف أو السعر أو المعاملة.", "Another: what they liked about the visit, the price or the care.", "الاسم الأول"),
          q("رأي تالت، بعد موافقة صاحبه المكتوبة.", "A third, with its author's written consent.", "الاسم الأول"),
        ],
      })], d({ valign: "end" })),
    ], d({ gap: 11 }, undefined, { gap: 7 })),
  ]),
};
