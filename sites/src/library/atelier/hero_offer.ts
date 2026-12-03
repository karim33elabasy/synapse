// Atelier · hero_offer (art-direction § 4.2.5, landing recipe A): the offer above the fold, calmly. Start: what the
// offer is in one Naskh line, why it is safe, WhatsApp first; end: the offer card with the example price struck
// against the usual one and the instalments line. The prices are EXAMPLES the clinic replaces (the note says so).
// The eyebrow and the CTA name the treatment, not «عرض الشهر» / «احجز العرض»: the offer card hides until confirmed.
import type { Design } from "../types.ts";
import { col, d, el, eyebrow, h, lead, p, payments, row, sec, T } from "../dsl.ts";
import { waFirst } from "./kit.ts";

export const heroOffer: Design = {
  key: "atelier_hero_offer",
  theme: "atelier",
  category: "hero",
  pattern: "hero_offer",
  name: T("هيرو عرض بسعر واضح", "Offer hero with a clear price"),
  tags: ["هيرو", "عرض", "سعر", "إعلان", "واتساب", "hero", "offer", "price", "ads", "landing"],
  vertical: "dental",
  section: sec({ anchor: "special" }, d({ pad: "airy" }, undefined, { pt: 6, pb: 9 }), [
    row("7-5", [
      col([
        eyebrow("تبييض الأسنان · {branch}", "Teeth whitening · {branch}"),
        h("h1", "ابتسامة أفتح | في {accent:جلسة} واحدة.", "A brighter smile | in {accent:one} visit."),
        lead("كشف، تنظيف وتلميع، وبعدهم جلسة تبييض بالليزر — بعد ما نتأكد إن سنانك ولثتك مناسبين للتبييض.",
          "An exam, scaling and polishing, then a laser whitening session — once we have checked your teeth and gums suit it."),
        waFirst("احجز على واتساب", "Book on WhatsApp"),
        p("بنرد على الرسايل في مواعيد العيادة، وبنأكد الميعاد معاك قبل ما تيجي.", "We answer messages during clinic hours and confirm the visit before you come.", d({ fs: "sm", color: "muted" })),
      ], d({ gap: 6 }, undefined, { gap: 5 }, { anim: "fade-up" })),
      col([el("offer", {
        title: T("تنظيف وتبييض بالليزر", "Scaling and laser whitening"),
        body: T("كشف وصور، تنظيف وتلميع، وجلسة تبييض في نفس اليوم.", "Exam and photos, scaling and polishing, and a whitening session the same day."),
        price: 2400, old_price: 3200, sticker: T("-25%", "-25%"),
        note: T("السعر يبدأ من، والنهائي بعد الكشف.", "Starting price; the final price after the check-up."),
      }), payments([])], d({ valign: "center", gap: 5 })),
    ], d({ gap: 11 }, undefined, { gap: 7 })),
  ]),
};
