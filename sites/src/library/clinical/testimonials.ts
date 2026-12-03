// Clinical · testimonials (art-direction § 4.7 quote_large): split — title and a consent line at the start, one
// patient's words large in the display face at the end, first name only (no stock faces, no invented rating). The quotes are EXAMPLES: the widget shows only
// items marked consented, and the clinic replaces them with real reviews.
import type { Design } from "../types.ts";
import { col, d, el, eyebrow, h, p, row, sec, T } from "../dsl.ts";

export const testimonials: Design = {
  key: "clinical_trust_reviews",
  theme: "clinical",
  category: "trust",
  pattern: "quotes",
  name: T("آراء المرضى بموافقتهم", "Patient reviews (with consent)"),
  tags: ["آراء", "تقييمات", "مرضى", "reviews", "testimonials", "patients"],
  vertical: null,
  section: sec({ anchor: "reviews", menu: T("آراء", "Reviews") }, d({ pad: "normal" }), [
    row("4-8", [
      col([
        eyebrow("آراء المرضى", "Patients say"),
        h("h2", "اللي جُم قبلك {accent:بيقولوا} إيه.", "What people who came before you {accent:say}."),
        p("كل رأي هنا منشور بموافقة صاحبه ومن غير تعديل.", "Every review here is published with its author's consent, unedited."),
      ], d({ gap: 4 })),
      col([el("testimonials", { variant: "quote_large", items: [
        { text: T("الميعاد كان مظبوط والدكتور شرحلي كل حاجة قبل ما يبدأ. أول مرة أعرف السعر قبل ما أدخل.", "The appointment was on time and the doctor explained everything first. The first time I knew the price before going in."), name: "منى ع.", consented: true },
        { text: T("حجزت على واتساب الصبح واتأكد الميعاد في نفس اليوم. المكان نضيف والاستقبال محترم.", "I booked on WhatsApp in the morning and it was confirmed the same day. Clean place, polite reception."), name: "أحمد س.", consented: true },
        { text: T("عملت التحاليل والكشف في زيارة واحدة، والدكتور كلمني بالنتايج بنفسه.", "Tests and the visit in one trip, and the doctor called me with the results himself."), name: "هبة م.", consented: true },
      ] })]),
    ], d({ gap: 10 }, undefined, { gap: 6 })),
  ]),
};
